import Cocoa
import SwiftUI
import AVFoundation

// MARK: - Calibrage de « Hey Pomme »
//
// Pom demande de dire « Hey Pomme » seul, puis cinq vraies questions. Chaque fois qu'il entend une phrase
// suivie d'un silence, il la découpe, vérifie qu'elle ressemble aux précédentes, et la garde.

/// Repère dans le flux du micro chaque phrase courte suivie d'un silence.
final class UtteranceCutter {
    var onLevel: ((Float) -> Void)?
    var onSegment: (([Float]) -> Void)?
    var onTooLong: (() -> Void)?

    private let step = 160                  // 10 ms à 16 kHz
    private var buffer: [Float] = []        // les 4 dernières secondes
    private var bufferStart = 0             // position du premier échantillon gardé
    private var pending: [Float] = []
    private var position = 0                // échantillons analysés depuis le début
    private var frames = 0
    private var noise = NoiseLevel()
    private var loudRun = 0
    private var start: Int?                 // début de la phrase en cours (en échantillons)
    private var lastLoud = 0
    private var waitQuiet = false

    func feed(_ samples: [Float]) {
        buffer += samples
        pending += samples
        while pending.count >= step {
            let chunk = pending.prefix(step)
            pending.removeFirst(step)
            var sum: Float = 0
            for v in chunk { sum += v * v }
            let db = 10 * log10(max(sum / Float(step), 1e-10))
            position += step
            frames += 1
            analyze(db)
        }
        let keep = 16_000 * 7
        if buffer.count > keep, start == nil || start! - bufferStart > buffer.count - keep {
            let drop = buffer.count - keep
            buffer.removeFirst(drop)
            bufferStart += drop
        }
    }

    private func analyze(_ db: Float) {
        noise.add(db)
        let noiseDb = noise.db
        if frames % 5 == 0 { onLevel?(min(1, max(0, (db - noiseDb) / 35))) }
        guard frames > 30 else { return }   // 0,3 s pour connaître le bruit de la pièce
        let loud = db > noiseDb + 15
        if let s = start {
            if db > noiseDb + 10 { lastLoud = position }
            if position - s > 16_000 * 6 {
                start = nil; waitQuiet = true
                onTooLong?()
            } else if position - lastLoud >= 8_000 {          // 0,5 s de silence : la phrase est finie
                let from = max(bufferStart, s) - bufferStart
                let to = position - bufferStart
                start = nil
                if from < to, to <= buffer.count { onSegment?(Array(buffer[from..<to])) }
            }
        } else {
            if waitQuiet { if !loud { loudRun = 0; waitQuiet = db > noiseDb + 10 }; return }
            loudRun = loud ? loudRun + 1 : 0
            if loudRun >= 3 {
                start = max(0, position - step * 3 - 6_400)   // 0,4 s avant : le bruit de fond compte aussi
                lastLoud = position
                loudRun = 0
            }
        }
    }
}

@MainActor
final class WakeCalibrationModel: ObservableObject {
    enum Phase { case intro, record, done }
    enum Tone { case info, good, retry }

    /// Ce qu'on dit à chaque étape : « Hey Pomme » seul, puis de vraies questions.
    static let phrases = [
        "Hey Pomme",
        "Hey Pomme, quel temps fait-il ?",
        "Hey Pomme, quelle heure est-il ?",
        "Hey Pomme, mets un minuteur de cinq minutes.",
        "Hey Pomme, ouvre mes notes.",
        "Hey Pomme, raconte-moi une blague.",
    ]
    static let total = phrases.count
    @Published var phase: Phase = .intro
    @Published var count = 0
    @Published var levels: [CGFloat] = Array(repeating: 0, count: 28)
    @Published var note = ""
    @Published var tone: Tone = .info
    @Published var micDenied = false

    /// Le calibrage est enregistré.
    var onSaved: (() -> Void)?
    var onClose: (() -> Void)?

    private var examples: [WakeExample] = []
    private var refused: [WakeExample] = []
    private var engine: AVAudioEngine?
    private let queue = DispatchQueue(label: "pom.calibrage")
    private let resampler = Resampler16k()
    private let cutter = UtteranceCutter()

    init() {
        cutter.onLevel = { [weak self] l in DispatchQueue.main.async { self?.push(level: CGFloat(l)) } }
        cutter.onSegment = { [weak self] s in DispatchQueue.main.async { self?.got(s) } }
        cutter.onTooLong = { [weak self] in
            DispatchQueue.main.async { self?.say("C'était un peu long : dis juste la phrase affichée.", .retry) }
        }
    }

    func reset() {
        stopMic()
        phase = .intro; count = 0; examples = []; note = ""; tone = .info; micDenied = false
        levels = Array(repeating: 0, count: levels.count)
    }

    func begin() {
        examples = []; refused = []; count = 0
        say("J'écoute…", .info)
        withAnimation(.easeInOut(duration: 0.25)) { phase = .record }
        AVCaptureDevice.requestAccess(for: .audio) { ok in
            DispatchQueue.main.async {
                guard self.phase == .record else { return }
                if ok { self.startMic() } else { self.micDenied = true; self.say("Pom n'a pas accès au micro.", .retry) }
            }
        }
    }

    func stopMic() {
        guard let engine else { return }
        engine.stop()
        engine.inputNode.removeTap(onBus: 0)
        self.engine = nil
    }

    private func startMic() {
        stopMic()
        let e = AVAudioEngine()
        let input = e.inputNode
        input.installTap(onBus: 0, bufferSize: 1024, format: input.outputFormat(forBus: 0)) { [weak self] buffer, _ in
            guard let self else { return }
            let s = self.resampler.convert(buffer)
            guard !s.isEmpty else { return }
            self.queue.async { self.cutter.feed(s) }
        }
        e.prepare()
        do { try e.start(); engine = e } catch {
            input.removeTap(onBus: 0)
            say("Le micro ne répond pas. Réessaie dans un instant.", .retry)
        }
    }

    private func push(level: CGFloat) {
        guard phase == .record else { return }
        levels.removeFirst()
        levels.append(level)
    }

    private func say(_ text: String, _ t: Tone) {
        withAnimation(.easeOut(duration: 0.2)) { note = text; tone = t }
    }

    private func got(_ samples: [Float]) {
        guard phase == .record, count < Self.total else { return }
        // Étape 1 : « Hey Pomme » seul. Ensuite, une vraie phrase dont on garde le « Hey Pomme » du début.
        let taken = examples.isEmpty ? WakeExample(samples: samples) : WakeExample(phrase: samples, like: examples)
        guard let ex = taken else {
            say("Je n'ai pas bien entendu. Redis-le un peu plus fort.", .retry)
            return
        }
        // Doit ressembler aux précédents : sinon c'était sans doute un autre bruit ou une autre phrase.
        func distance(_ a: WakeExample, _ b: WakeExample) -> Float {
            let f = WakeFeatures.floor(a.noise, b.noise)
            return WakeFeatures.cost(template: a.features(floor: f), against: b.features(floor: f), tail: 6)
        }
        if !examples.isEmpty {
            let nearest = examples.map { distance(ex, $0) }.min()!
            if nearest > 0.6 {
                // Deux refus de suite qui se ressemblent : c'étaient les premières prises qui étaient ratées.
                if let last = refused.last, distance(ex, last) <= 0.6, examples.count <= 2 {
                    examples = [last]
                    refused = []
                    withAnimation(.spring(response: 0.35, dampingFraction: 0.8)) { count = 1 }
                } else {
                    refused = [ex]
                    say("Ça ne ressemblait pas aux autres. Redis la phrase, en commençant par « Hey Pomme ».", .retry)
                    return
                }
            }
        }
        refused = []
        examples.append(ex)
        withAnimation(.spring(response: 0.35, dampingFraction: 0.8)) { count = examples.count }
        if count < Self.total {
            say(["Parfait.", "Très bien.", "Encore une fois.", "C'est noté.", "Presque fini."][min(count - 1, 4)], .good)
            return
        }
        stopMic()
        guard let model = WakeModel(examples: examples), (try? model.save()) != nil else {
            say("Je n'ai pas pu enregistrer le calibrage. Recommence.", .retry)
            examples = []; count = 0
            startMic()
            return
        }
        onSaved?()
        withAnimation(.easeInOut(duration: 0.3)) { phase = .done }
    }
}

struct WakeCalibrationView: View {
    @ObservedObject var model: WakeCalibrationModel

    var body: some View {
        ZStack {
            switch model.phase {
            case .intro: intro.transition(.opacity.combined(with: .scale(scale: 0.98)))
            case .record: record.transition(.opacity.combined(with: .scale(scale: 0.98)))
            case .done: done.transition(.opacity.combined(with: .scale(scale: 0.98)))
            }
        }
        .padding(.horizontal, 36)
        .padding(.top, 40)
        .padding(.bottom, 28)
        .frame(width: 440, height: 420)
    }

    private func badge(_ symbol: String, _ color: Color) -> some View {
        Image(systemName: symbol)
            .font(.system(size: 30, weight: .medium))
            .foregroundStyle(color)
            .frame(width: 76, height: 76)
            .background(Circle().fill(color.opacity(0.12)))
    }

    private var intro: some View {
        VStack(spacing: 14) {
            badge("waveform", .accentColor)
            Text("Apprends « Hey Pomme » à Pom")
                .font(.system(size: 21, weight: .bold, design: .rounded))
                .multilineTextAlignment(.center)
            Text("Tu vas dire « Hey Pomme » seul, puis cinq vraies questions qui commencent par « Hey Pomme », d'une voix normale. Pom retient comment ce mot sonne chez toi, pour réagir dès qu'il l'entend.")
                .font(.system(size: 13))
                .foregroundStyle(.secondary)
                .multilineTextAlignment(.center)
                .fixedSize(horizontal: false, vertical: true)
            Label("Tout reste sur ton Mac.", systemImage: "lock.fill")
                .font(.system(size: 11.5))
                .foregroundStyle(.tertiary)
            Spacer()
            HStack(spacing: 10) {
                Button("Plus tard") { model.onClose?() }
                    .controlSize(.large)
                Button("Commencer") { model.begin() }
                    .controlSize(.large)
                    .buttonStyle(.borderedProminent)
                    .keyboardShortcut(.defaultAction)
            }
        }
    }

    private var record: some View {
        VStack(spacing: 0) {
            HStack(spacing: 8) {
                ForEach(0..<WakeCalibrationModel.total, id: \.self) { i in
                    Circle()
                        .fill(i < model.count ? Color.accentColor : Color.primary.opacity(0.12))
                        .frame(width: 9, height: 9)
                        .overlay(Circle().stroke(Color.accentColor, lineWidth: 1.5)
                            .opacity(i == model.count ? 1 : 0)
                            .frame(width: 13, height: 13))
                }
            }
            .frame(height: 16)
            Spacer().frame(height: 30)
            Text("Dis « \(WakeCalibrationModel.phrases[min(model.count, WakeCalibrationModel.total - 1)]) »")
                .font(.system(size: model.count == 0 ? 26 : 21, weight: .bold, design: .rounded))
                .multilineTextAlignment(.center)
                .fixedSize(horizontal: false, vertical: true)
                .padding(.horizontal, 24)
                .animation(.easeInOut(duration: 0.25), value: model.count)
            Text("\(min(model.count + 1, WakeCalibrationModel.total)) sur \(WakeCalibrationModel.total)")
                .font(.system(size: 13, weight: .medium))
                .foregroundStyle(.secondary)
                .monospacedDigit()
                .padding(.top, 6)
            Spacer().frame(height: 34)
            HStack(alignment: .center, spacing: 4) {
                ForEach(model.levels.indices, id: \.self) { i in
                    Capsule()
                        .fill(Color.accentColor.opacity(0.35 + 0.65 * Double(model.levels[i])))
                        .frame(width: 5, height: 6 + 46 * model.levels[i])
                }
            }
            .frame(height: 56)
            .animation(.easeOut(duration: 0.12), value: model.levels)
            Spacer().frame(height: 26)
            HStack(spacing: 6) {
                if model.tone != .info {
                    Image(systemName: model.tone == .good ? "checkmark.circle.fill" : "arrow.counterclockwise.circle.fill")
                        .foregroundStyle(model.tone == .good ? Color.green : Color.orange)
                }
                Text(model.note)
                    .foregroundStyle(model.tone == .retry ? .primary : .secondary)
            }
            .font(.system(size: 13))
            .frame(height: 20)
            .id(model.note)
            Spacer()
            Button("Annuler") { model.onClose?() }
                .buttonStyle(.borderless)
                .foregroundStyle(.secondary)
        }
    }

    private var done: some View {
        VStack(spacing: 14) {
            badge("checkmark", .green)
            Text("C'est prêt")
                .font(.system(size: 21, weight: .bold, design: .rounded))
            Text("Dis « Hey Pomme » quand tu veux : Pom réagit dès qu'il l'entend. Tu pourras refaire le calibrage depuis son menu.")
                .font(.system(size: 13))
                .foregroundStyle(.secondary)
                .multilineTextAlignment(.center)
                .fixedSize(horizontal: false, vertical: true)
            Spacer()
            HStack(spacing: 10) {
                Button("Recommencer") { model.begin() }
                    .controlSize(.large)
                Button("Terminé") { model.onClose?() }
                    .controlSize(.large)
                    .buttonStyle(.borderedProminent)
                    .keyboardShortcut(.defaultAction)
            }
        }
    }
}
