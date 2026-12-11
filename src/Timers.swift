import Cocoa
import SwiftUI

// MARK: - Minuteur, chrono et pomodoro

/// Ce que montre la barre au-dessus de Pom. Le temps se calcule à l'affichage (pas de mise à jour chaque seconde).
struct PomTimerState: Equatable {
    enum Kind: Equatable { case countdown, stopwatch, work, pause, longPause }
    var kind: Kind
    var name: String? = nil
    /// Durée de la phase en secondes ; 0 pour le chrono.
    var duration: Double = 0
    /// Départ de la tranche en cours ; nil = en pause.
    var startedAt: Date? = Date()
    /// Secondes déjà écoulées avant `startedAt`.
    var banked: Double = 0
    var finished = false
    /// Pomodoro : session de travail en cours et nombre prévu (0 = sans fin).
    var round = 0
    var rounds = 0

    var isPomodoro: Bool { kind == .work || kind == .pause || kind == .longPause }
    var paused: Bool { startedAt == nil && !finished }
    func elapsed(at now: Date) -> Double { banked + (startedAt.map { now.timeIntervalSince($0) } ?? 0) }
    func remaining(at now: Date) -> Double { max(0, duration - elapsed(at: now)) }
    /// Ce qu'affiche l'horloge : le temps restant, ou le temps écoulé pour le chrono.
    func shown(at now: Date) -> Double { kind == .stopwatch ? elapsed(at: now) : remaining(at: now) }

    var title: String {
        if finished { return isPomodoro ? "Pomodoro fini" : (name ?? "Minuteur") + " · fini" }
        switch kind {
        case .countdown: return name ?? "Minuteur"
        case .stopwatch: return name ?? "Chrono"
        case .work: return rounds > 0 ? "Travail \(round)/\(rounds)" : "Travail · \(round)"
        case .pause: return "Pause"
        case .longPause: return "Grande pause"
        }
    }

    static func clock(_ t: Double) -> String {
        let s = Int(t.rounded(.up))
        let h = s / 3600, m = (s % 3600) / 60, sec = s % 60
        return h > 0 ? String(format: "%d:%02d:%02d", h, m, sec) : String(format: "%d:%02d", m, sec)
    }
}

/// Lance et fait avancer le minuteur ; un seul à la fois, posé au-dessus de Pom.
@MainActor
final class PomTimers {
    /// Une action demandée par Claude dans sa réponse, par une balise [[…]].
    enum Command {
        case countdown(Double, String?)
        case stopwatch(String?)
        case pomodoro(Pomodoro)
        case pause, resume, stop, skip
        case add(Double)
    }

    struct Pomodoro {
        var work: Double = 25 * 60
        var short: Double = 5 * 60
        var long: Double = 15 * 60
        /// Sessions de travail avant une grande pause (0 = jamais).
        var every = 4
        /// Sessions de travail en tout (0 = sans fin).
        var rounds = 0
    }

    let mood: Mood
    /// Pom l'annonce : une phrase dans sa bulle, un petit saut.
    var onAnnounce: ((String) -> Void)?
    private var pomodoro: Pomodoro?
    private var endWork: DispatchWorkItem?
    private var clearWork: DispatchWorkItem?

    /// État lisible par la question suivante (Claude sait ce qui tourne).
    nonisolated(unsafe) static var status = ""

    init(mood: Mood) { self.mood = mood }

    func run(_ commands: [Command]) { commands.forEach(run) }

    func run(_ c: Command) {
        switch c {
        case .countdown(let d, let name):
            pomodoro = nil
            start(PomTimerState(kind: .countdown, name: name, duration: max(1, d)))
        case .stopwatch(let name):
            pomodoro = nil
            start(PomTimerState(kind: .stopwatch, name: name))
        case .pomodoro(let p):
            pomodoro = p
            start(PomTimerState(kind: .work, duration: p.work, round: 1, rounds: p.rounds))
        case .pause: pause()
        case .resume: resume()
        case .stop: stop()
        case .skip: advance(announce: true)
        case .add(let d):
            guard var t = mood.timer, !t.finished, t.kind != .stopwatch else { return }
            let now = Date()
            t.duration = max(t.elapsed(at: now) + 1, t.duration + d)
            mood.timer = t
            schedule()
        }
        publishStatus()
    }

    func toggle() { if mood.timer?.paused == true { resume() } else { pause() }; publishStatus() }

    func pause() {
        guard var t = mood.timer, let s = t.startedAt, !t.finished else { return }
        t.banked += Date().timeIntervalSince(s)
        t.startedAt = nil
        mood.timer = t
        endWork?.cancel(); endWork = nil
    }

    func resume() {
        guard var t = mood.timer, t.startedAt == nil, !t.finished else { return }
        t.startedAt = Date()
        mood.timer = t
        schedule()
    }

    func stop() {
        endWork?.cancel(); endWork = nil
        clearWork?.cancel(); clearWork = nil
        pomodoro = nil
        mood.timer = nil
        publishStatus()
    }

    private func start(_ t: PomTimerState) {
        clearWork?.cancel(); clearWork = nil
        mood.timer = t
        schedule()
    }

    /// Prévoit la fin de la phase en cours.
    private func schedule() {
        endWork?.cancel(); endWork = nil
        guard let t = mood.timer, t.kind != .stopwatch, t.startedAt != nil, !t.finished else { return }
        let work = DispatchWorkItem { [weak self] in MainActor.assumeIsolated { self?.phaseEnded() } }
        endWork = work
        DispatchQueue.main.asyncAfter(deadline: .now() + t.remaining(at: Date()), execute: work)
    }

    private func phaseEnded() {
        endWork = nil
        NSSound(named: "Glass")?.play()
        guard let t = mood.timer else { return }
        if t.kind == .countdown {
            finish(say: t.name.map { "\($0) : c'est l'heure !" } ?? "Minuteur terminé !")
        } else {
            advance(announce: true)
        }
        publishStatus()
    }

    /// Pomodoro : passe du travail à la pause et inversement (ou s'arrête après la dernière session).
    private func advance(announce: Bool) {
        guard let p = pomodoro, let t = mood.timer, t.isPomodoro else { return }
        var next = PomTimerState(kind: .work, duration: p.work, round: t.round, rounds: p.rounds)
        if t.kind == .work {
            if p.rounds > 0 && t.round >= p.rounds {
                finish(say: "Pomodoro fini, bravo !")
                return
            }
            let long = p.every > 0 && t.round % p.every == 0 && p.long > 0
            next.kind = long ? .longPause : .pause
            next.duration = long ? p.long : p.short
            if announce { onAnnounce?((long ? "Grande pause" : "Pause") + " : " + Self.words(next.duration)) }
        } else {
            next.round = t.round + 1
            if announce { onAnnounce?("Au travail ! " + (p.rounds > 0 ? "Session \(next.round)/\(p.rounds)" : Self.words(p.work))) }
        }
        start(next)
    }

    private func finish(say text: String) {
        guard var t = mood.timer else { return }
        t.banked = t.duration
        t.startedAt = nil
        t.finished = true
        mood.timer = t
        onAnnounce?(text)
        let work = DispatchWorkItem { [weak self] in MainActor.assumeIsolated { self?.stop() } }
        clearWork = work
        DispatchQueue.main.asyncAfter(deadline: .now() + 12, execute: work)
    }

    private func publishStatus() {
        guard let t = mood.timer, !t.finished else { Self.status = ""; return }
        let now = Date()
        var s = "\nEn ce moment au-dessus de toi : \(t.title), "
        s += t.kind == .stopwatch ? "\(PomTimerState.clock(t.elapsed(at: now))) écoulées" : "\(PomTimerState.clock(t.remaining(at: now))) restantes"
        if t.paused { s += " (en pause)" }
        if let p = pomodoro, t.isPomodoro {
            s += " ; pomodoro \(Self.words(p.work)) de travail, \(Self.words(p.short)) de pause"
            if p.every > 0 { s += ", \(Self.words(p.long)) de grande pause toutes les \(p.every) sessions" }
        }
        Self.status = s + "."
    }

    static func words(_ t: Double) -> String {
        let s = Int(t.rounded())
        let h = s / 3600, m = (s % 3600) / 60, sec = s % 60
        var parts: [String] = []
        if h > 0 { parts.append("\(h) h") }
        if m > 0 { parts.append(h > 0 ? String(format: "%02d", m) : "\(m) min") }
        if sec > 0 { parts.append("\(sec) s") }
        return parts.isEmpty ? "0 s" : parts.joined(separator: " ")
    }

    // MARK: Balises dans la réponse de Claude

    /// À ajouter au rôle de Pom.
    nonisolated static var prompt: String {
        var s = "\n\nTu peux lancer un minuteur, un chronomètre ou un pomodoro : il s'affiche dans une petite barre juste au-dessus de toi. "
        s += "Dès qu'on te le demande, fais-le tout de suite, sans demander de confirmation, en suivant la demande au plus près (durées, nombre de sessions, nom), et annonce-le en une courte phrase. "
        s += "Pour cela ajoute tout à la fin de ta réponse une de ces balises :\n"
        s += "[[minuteur: 10m]] : compte à rebours (durée avec h, m, s, par exemple 1h30, 45s, 7m30s ; un nom après une barre si utile : [[minuteur: 12m | Pâtes]]) ;\n"
        s += "[[chrono]] : chronomètre qui monte ;\n"
        s += "[[pomodoro: travail=25 pause=5 longue=15 cycles=4 tours=0]] : alterne tout seul travail et pause (minutes ; cycles = sessions de travail avant une grande pause, 0 pour jamais ; tours = sessions de travail en tout, 0 pour sans fin). Sans précision : 25, 5, 15, 4, 0 ;\n"
        s += "[[pause-minuteur]], [[reprendre-minuteur]], [[arret-minuteur]], [[passer-minuteur]] (passe à la phase suivante du pomodoro), [[ajouter-minuteur: 5m]] (ou -5m pour en retirer).\n"
        s += "Un seul à la fois : en lancer un remplace l'actuel. Pour changer un pomodoro en cours, relance-le avec les nouvelles valeurs."
        return s + status
    }

    nonisolated static func extract(_ text: String) -> (String, [Command]) {
        let pattern = #"\[\[\s*(minuteur|chrono|chronom[eè]tre|pomodoro|pause-minuteur|reprendre-minuteur|arr[eê]t-minuteur|passer-minuteur|ajouter-minuteur)\s*(?::\s*(.*?))?\s*\]\]"#
        guard let re = try? NSRegularExpression(pattern: pattern, options: [.caseInsensitive, .dotMatchesLineSeparators]) else { return (text, []) }
        let ns = text as NSString
        let matches = re.matches(in: text, range: NSRange(location: 0, length: ns.length))
        guard !matches.isEmpty else { return (text, []) }
        var commands: [Command] = []
        for m in matches {
            let verb = ns.substring(with: m.range(at: 1)).lowercased()
            let arg = m.range(at: 2).location == NSNotFound ? "" : ns.substring(with: m.range(at: 2))
            let (value, name) = split(arg)
            switch verb {
            case "minuteur":
                if let d = duration(value) { commands.append(.countdown(d, name)) }
            case "chrono", "chronomètre", "chronometre":
                commands.append(.stopwatch(name ?? (value.isEmpty ? nil : value)))
            case "pomodoro": commands.append(.pomodoro(pomodoro(value)))
            case "pause-minuteur": commands.append(.pause)
            case "reprendre-minuteur": commands.append(.resume)
            case "passer-minuteur": commands.append(.skip)
            case "ajouter-minuteur":
                let neg = value.trimmingCharacters(in: .whitespaces).hasPrefix("-")
                if let d = duration(value) { commands.append(.add(neg ? -d : d)) }
            default: commands.append(.stop)
            }
        }
        let clean = re.stringByReplacingMatches(in: text, range: NSRange(location: 0, length: ns.length), withTemplate: "")
            .trimmingCharacters(in: .whitespacesAndNewlines)
        return (clean, commands)
    }

    private nonisolated static func split(_ arg: String) -> (String, String?) {
        let parts = arg.split(separator: "|", maxSplits: 1).map { $0.trimmingCharacters(in: .whitespaces) }
        let name = parts.count > 1 && !parts[1].isEmpty ? parts[1] : nil
        return (parts.first ?? "", name)
    }

    /// « 25 », « 25m », « 1h30 », « 90s », « 7m30s », « 1,5h » → secondes (un nombre seul = minutes).
    nonisolated static func duration(_ s: String) -> Double? {
        let text = s.lowercased().replacingOccurrences(of: ",", with: ".")
        guard let re = try? NSRegularExpression(pattern: #"(\d+(?:\.\d+)?)\s*(h|heures?|mn|min|minutes?|m|s|sec|secondes?)?"#) else { return nil }
        let ns = text as NSString
        var total = 0.0, lastUnit = ""
        for m in re.matches(in: text, range: NSRange(location: 0, length: ns.length)) {
            guard let v = Double(ns.substring(with: m.range(at: 1))) else { continue }
            var unit = m.range(at: 2).location == NSNotFound ? "" : ns.substring(with: m.range(at: 2))
            // « 1h30 » : le nombre après les heures compte en minutes.
            if unit.isEmpty { unit = lastUnit.hasPrefix("h") ? "m" : lastUnit.hasPrefix("m") ? "s" : "m" }
            total += unit.hasPrefix("h") ? v * 3600 : unit.hasPrefix("s") ? v : v * 60
            lastUnit = unit
        }
        return total > 0 ? total : nil
    }

    private nonisolated static func pomodoro(_ s: String) -> Pomodoro {
        var p = Pomodoro()
        guard let re = try? NSRegularExpression(pattern: #"([a-zé]+)\s*=\s*([0-9hms.,]+)"#, options: .caseInsensitive) else { return p }
        let ns = s as NSString
        for m in re.matches(in: s, range: NSRange(location: 0, length: ns.length)) {
            let key = ns.substring(with: m.range(at: 1)).lowercased()
            let raw = ns.substring(with: m.range(at: 2))
            let count = Int(raw.filter(\.isNumber)) ?? 0
            switch key {
            case "travail", "work": if let d = duration(raw) { p.work = d }
            case "pause", "courte": if let d = duration(raw) { p.short = d }
            case "longue", "grande": p.long = duration(raw) ?? 0
            case "cycles", "cycle": p.every = count
            case "tours", "sessions", "rounds": p.rounds = count
            default: break
            }
        }
        return p
    }
}

/// La barre au-dessus de Pom : nom, temps en gras, et de quoi mettre en pause, passer ou fermer.
struct TimerBar: View {
    let state: PomTimerState
    var onToggle: () -> Void = {}
    var onSkip: () -> Void = {}
    var onClose: () -> Void = {}
    var onMinimize: () -> Void = {}

    static func width(_ s: PomTimerState) -> CGFloat { s.isPomodoro && !s.finished ? 264 : 240 }

    private var icon: String {
        if state.finished { return "checkmark" }
        switch state.kind {
        case .countdown: return "timer"
        case .stopwatch: return "stopwatch"
        case .work: return "pencil"
        case .pause, .longPause: return "cup.and.saucer.fill"
        }
    }
    private var tint: Color {
        state.kind == .pause || state.kind == .longPause ? Color(red: 0.22, green: 0.56, blue: 0.38) : Color.primary.opacity(0.85)
    }

    var body: some View {
        TimelineView(.periodic(from: .now, by: 0.25)) { ctx in
            let now = ctx.date
            HStack(spacing: 8) {
                button("arrow.down.right.and.arrow.up.left", help: "Réduire le minuteur", onMinimize)
                ZStack {
                    if state.kind != .stopwatch {
                        Circle().stroke(Color.primary.opacity(0.2), lineWidth: 2)
                        Circle()
                            .trim(from: 0, to: state.duration > 0 ? min(1, state.elapsed(at: now) / state.duration) : 0)
                            .stroke(tint, style: StrokeStyle(lineWidth: 2, lineCap: .round))
                            .rotationEffect(.degrees(-90))
                    }
                    Image(systemName: icon)
                        .font(.system(size: 9, weight: .bold))
                        .foregroundStyle(.primary)
                }
                .frame(width: 20, height: 20)
                Text(state.title)
                    .font(.system(size: 12, weight: .semibold, design: .rounded))
                    .foregroundStyle(Color.primary.opacity(0.85))
                    .lineLimit(1)
                Spacer(minLength: 2)
                Text(PomTimerState.clock(state.shown(at: now)))
                    .font(.system(size: 15, weight: .bold, design: .rounded))
                    .monospacedDigit()
                    .foregroundStyle(.primary)
                    .opacity(state.paused ? 0.45 : 1)
                if !state.finished {
                    button(state.paused ? "play.fill" : "pause.fill", help: state.paused ? "Reprendre" : "Pause", onToggle)
                    if state.isPomodoro { button("forward.end.fill", help: "Passer à la suite", onSkip) }
                }
                button("xmark", help: "Arrêter", onClose)
            }
        }
        .padding(.leading, 6).padding(.trailing, 5).padding(.vertical, 5)
        .frame(width: Self.width(state))
        .background(TimerBar.backdrop(Capsule()))
        .overlay(Capsule().strokeBorder(Color.primary.opacity(0.12), lineWidth: 0.5))
        .shadow(color: .black.opacity(0.14), radius: 6, y: 2)
    }

    /// Fond assez opaque pour rester lisible sur un fond clair comme sombre.
    static func backdrop<S: Shape>(_ shape: S) -> some View {
        ZStack {
            shape.fill(.regularMaterial)
            shape.fill(Color(nsColor: .windowBackgroundColor).opacity(0.7))
        }
    }

    private func button(_ symbol: String, help: String, _ action: @escaping () -> Void) -> some View {
        Button(action: action) {
            Image(systemName: symbol)
                .font(.system(size: 8.5, weight: .bold)).foregroundStyle(Color.primary.opacity(0.85))
                .frame(width: 20, height: 20)
                .background(Color.primary.opacity(0.14), in: Circle())
                .contentShape(Circle())
        }
        .buttonStyle(.plain)
        .help(help)
    }
}

/// Minuteur réduit : un rond avec le temps au centre et l'anneau de progression sur le bord.
/// Un clic met en pause ou reprend ; le mini-Pom, en bas à droite, rend sa forme à la barre.
struct TimerMini: View {
    let state: PomTimerState
    var onToggle: () -> Void = {}

    private var tint: Color {
        state.kind == .pause || state.kind == .longPause ? Color(red: 0.22, green: 0.56, blue: 0.38) : Color.primary.opacity(0.85)
    }

    var body: some View {
        TimelineView(.periodic(from: .now, by: 0.25)) { ctx in
            let now = ctx.date
            ZStack {
                if state.kind != .stopwatch {
                    Circle().stroke(Color.primary.opacity(0.15), lineWidth: 3).padding(3)
                    Circle()
                        .trim(from: 0, to: state.duration > 0 ? min(1, state.elapsed(at: now) / state.duration) : 0)
                        .stroke(tint, style: StrokeStyle(lineWidth: 3, lineCap: .round))
                        .rotationEffect(.degrees(-90))
                        .padding(3)
                }
                Text(PomTimerState.clock(state.shown(at: now)))
                    .font(.system(size: 14, weight: .bold, design: .rounded))
                    .monospacedDigit()
                    .minimumScaleFactor(0.6)
                    .lineLimit(1)
                    .padding(.horizontal, 9)
                    .foregroundStyle(.primary)
                    .opacity(state.paused ? 0.45 : 1)
            }
        }
        .frame(width: Layout.miniDiameter, height: Layout.miniDiameter)
        .background(TimerBar.backdrop(Circle()))
        .overlay(Circle().strokeBorder(Color.primary.opacity(0.12), lineWidth: 0.5))
        .shadow(color: .black.opacity(0.14), radius: 6, y: 2)
        .contentShape(Circle())
        .onTapGesture { if !state.finished { onToggle() } }
        .help(state.paused ? "Reprendre" : "Pause")
    }
}
