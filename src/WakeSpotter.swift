import Foundation
import Accelerate
import AVFoundation

// MARK: - « Hey Pomme » par empreinte sonore
//
// Au calibrage, on enregistre 5 ou 6 « Hey Pomme ». Chaque exemple devient une suite
// d'empreintes (MFCC : la forme du son, 100 fois par seconde). En écoute, on compare en
// continu les dernières secondes du micro à ces exemples (alignement DTW, qui tolère un
// débit plus lent ou plus rapide). Rien ne quitte le Mac, et on n'attend pas la transcription.

enum WakeFeatures {
    static let rate: Double = 16_000
    static let frame = 400          // 25 ms
    static let hop = 160            // 10 ms
    static let nfft = 512
    static let mels = 26
    static let coeffs = 13          // on garde c1…c12 : c0 n'est que le volume

    private static let window: [Float] = vDSP.window(ofType: Float.self, usingSequence: .hamming, count: frame, isHalfWindow: false)
    private static let fft = vDSP.FFT(log2n: vDSP_Length(9), radix: .radix2, ofType: DSPSplitComplex.self)!

    /// Banc de filtres mel : `mels` triangles sur 60 Hz…7 600 Hz.
    private static let melBank: [[Float]] = {
        func mel(_ f: Double) -> Double { 2595 * log10(1 + f / 700) }
        func hz(_ m: Double) -> Double { 700 * (pow(10, m / 2595) - 1) }
        let lo = mel(60), hi = mel(7600)
        let pts = (0...(mels + 1)).map { hz(lo + (hi - lo) * Double($0) / Double(mels + 1)) }
        let bins = pts.map { Int(($0 / rate) * Double(nfft)) }
        return (0..<mels).map { m in
            var f = [Float](repeating: 0, count: nfft / 2 + 1)
            let a = bins[m], b = max(bins[m + 1], a + 1), c = max(bins[m + 2], b + 1)
            for k in a..<b where k < f.count { f[k] = Float(k - a) / Float(b - a) }
            for k in b..<c where k < f.count { f[k] = Float(c - k) / Float(c - b) }
            return f
        }
    }()

    private static let dct: [[Float]] = (0..<coeffs).map { i in
        (0..<mels).map { j in Float(cos(Double.pi * Double(i) / Double(mels) * (Double(j) + 0.5))) }
    }

    /// Une trame de `frame` échantillons → (énergie en dB, énergies des bandes mel).
    static func analyze(_ s: UnsafeBufferPointer<Float>) -> (db: Float, mel: [Float]) {
        var x = [Float](repeating: 0, count: nfft)
        var energy: Float = 0
        for i in 0..<frame {
            let v = s[i] - (i > 0 ? 0.97 * s[i - 1] : 0)   // pré-accentuation
            x[i] = v * window[i]
            energy += s[i] * s[i]
        }
        let db = 10 * log10(max(energy / Float(frame), 1e-10))
        var re = [Float](repeating: 0, count: nfft / 2), im = [Float](repeating: 0, count: nfft / 2)
        var power = [Float](repeating: 0, count: nfft / 2 + 1)
        re.withUnsafeMutableBufferPointer { rp in
            im.withUnsafeMutableBufferPointer { ip in
                var split = DSPSplitComplex(realp: rp.baseAddress!, imagp: ip.baseAddress!)
                x.withUnsafeBufferPointer { xp in
                    xp.baseAddress!.withMemoryRebound(to: DSPComplex.self, capacity: nfft / 2) {
                        vDSP_ctoz($0, 2, &split, 1, vDSP_Length(nfft / 2))
                    }
                }
                fft.forward(input: split, output: &split)
                power[0] = rp[0] * rp[0]
                power[nfft / 2] = ip[0] * ip[0]
                for k in 1..<(nfft / 2) { power[k] = rp[k] * rp[k] + ip[k] * ip[k] }
            }
        }
        return (db, melBank.map { max(vDSP.dot($0, power), 1e-10) })
    }

    /// Empreinte d'une trame. Chaque bande est relevée au niveau du bruit de fond (`floor`) :
    /// ce qui est sous le bruit ne compte pas, au calme comme dans une pièce bruyante.
    /// Liftrage puis longueur 1 : seule la forme du spectre compte, pas le volume ni le micro.
    static func mfcc(_ mel: [Float], floor: [Float]) -> [Float] {
        let low = (mel.max() ?? 0) * 3e-4             // et rien de plus de 35 dB sous la bande la plus forte
        let logMel = (0..<mels).map { log(max(mel[$0], floor[$0], low)) }
        var c = Array(dct.map { vDSP.dot($0, logMel) }.dropFirst())
        for i in c.indices { c[i] *= 1 + 11 * Float(sin(Double.pi * Double(i + 1) / 22)) }
        let norm = max(sqrt(vDSP.sumOfSquares(c)), 1e-6)
        return vDSP.divide(c, norm)
    }

    /// Un son entier → ses trames.
    static func frames(_ samples: [Float]) -> [(db: Float, mel: [Float])] {
        guard samples.count >= frame else { return [] }
        return samples.withUnsafeBufferPointer { p in
            stride(from: 0, through: samples.count - frame, by: hop).map {
                analyze(UnsafeBufferPointer(rebasing: p[$0..<($0 + frame)]))
            }
        }
    }

    /// Bruit de fond d'un enregistrement, bande par bande (les 15 % de trames les plus calmes).
    static func noise(_ mel: [[Float]]) -> [Float] {
        (0..<mels).map { b in
            let v = mel.map { $0[b] }.sorted()
            return v[v.count * 15 / 100]
        }
    }

    /// Le plancher commun à deux enregistrements : le plus bruyant des deux, un peu relevé.
    static func floor(_ a: [Float], _ b: [Float]) -> [Float] { zip(a, b).map { max($0, $1) * 3 } }

    /// Coût d'alignement moyen d'un exemple sur la fin de `x` (début libre, fin sur l'une des `tail` dernières trames).
    static func cost(template t: [[Float]], against x: [[Float]], tail: Int = 1) -> Float {
        let e = ends(template: t, against: x)
        guard !e.isEmpty else { return .infinity }
        return e[max(0, e.count - tail)...].min()!
    }

    /// Pour chaque trame du micro : l'écart si l'exemple se terminait là (début libre).
    static func ends(template t: [[Float]], against x: [[Float]]) -> [Float] {
        let n = t.count, m = x.count
        guard n > 1, m > 1 else { return [] }
        func d(_ i: Int, _ j: Int) -> Float { sqrt(vDSP.distanceSquared(t[i], x[j])) }
        let inf = Float.infinity
        var prev = (0..<m).map { d(0, $0) }        // début libre : la première trame de l'exemple peut tomber n'importe où
        var cur = [Float](repeating: inf, count: m)
        for i in 1..<n {
            for j in 0..<m {
                var best = prev[j] * 1.0 + 0.15    // l'exemple avance, le micro marque le pas
                if j >= 1 { best = min(best, prev[j - 1]) }
                if j >= 2 { best = min(best, prev[j - 2] + 0.15) }   // le micro va deux fois plus vite
                cur[j] = best + d(i, j)
            }
            swap(&prev, &cur)
        }
        return prev.map { $0 / Float(n) }
    }
}

/// Un « Hey Pomme » du calibrage : la partie parlée, et le bruit de fond de la pièce ce jour-là.
struct WakeExample: Codable {
    var mel: [[Float]]
    var noise: [Float]

    /// Refuse un enregistrement où l'on n'entend rien de net, ou trop court, ou trop long.
    init?(samples: [Float]) {
        let fr = WakeFeatures.frames(samples)
        guard fr.count > 30 else { return nil }
        let sorted = fr.map(\.db).sorted()
        let quiet = sorted[sorted.count / 10], peak = sorted[sorted.count - 1 - sorted.count / 50]
        guard peak - quiet > 15 else { return nil }
        let gate = quiet + (peak - quiet) * 0.3
        guard let a = fr.firstIndex(where: { $0.db > gate }), let b = fr.lastIndex(where: { $0.db > gate }) else { return nil }
        guard (25...200).contains(b - a) else { return nil }      // entre 0,25 s et 2 s
        let lo = max(0, a - 8), hi = min(fr.count - 1, b + 8)
        mel = fr[lo...hi].map(\.mel)
        noise = WakeFeatures.noise(fr.map(\.mel))
    }

    /// Une vraie phrase (« Hey Pomme, quel temps fait-il ? ») : on n'en garde que le « Hey Pomme »
    /// du début, repéré en l'alignant sur les exemples déjà enregistrés.
    init?(phrase samples: [Float], like refs: [WakeExample]) {
        guard !refs.isEmpty else { return nil }
        let fr = WakeFeatures.frames(samples)
        guard fr.count > 30 else { return nil }
        let sorted = fr.map(\.db).sorted()
        let quiet = sorted[sorted.count / 10], peak = sorted[sorted.count - 1 - sorted.count / 50]
        guard peak - quiet > 15 else { return nil }
        let gate = quiet + (peak - quiet) * 0.3
        guard let a = fr.firstIndex(where: { $0.db > gate }) else { return nil }
        let lo = max(0, a - 8)
        let longest = refs.map(\.mel.count).max()!, shortest = refs.map(\.mel.count).min()!
        let span = Array(fr[lo..<min(fr.count, lo + longest * 3 / 2 + 10)])
        let minLen = shortest * 7 / 10
        guard span.count > minLen else { return nil }
        let noise = WakeFeatures.noise(fr.map(\.mel))
        // Écart moyen aux exemples pour chaque fin possible ; la meilleure fin marque la fin de « Hey Pomme ».
        var total = [Float](repeating: 0, count: span.count)
        for r in refs.prefix(3) {
            let floor = WakeFeatures.floor(r.noise, noise)
            let e = WakeFeatures.ends(template: r.features(floor: floor), against: span.map { WakeFeatures.mfcc($0.mel, floor: floor) })
            for j in e.indices { total[j] += e[j] }
        }
        let best = (minLen..<span.count).min(by: { total[$0] < total[$1] })!
        mel = span[...best].map(\.mel)
        self.noise = noise
    }

    func features(floor: [Float]) -> [[Float]] { mel.map { WakeFeatures.mfcc($0, floor: floor) } }
}

/// Les exemples enregistrés et le seuil de décision, gardés dans ~/.claude/compagnon-chat/reveil.
struct WakeModel: Codable {
    var examples: [WakeExample]
    var threshold: Float
    var createdAt: Date

    static let dir = FileManager.default.homeDirectoryForCurrentUser.appendingPathComponent(".claude/compagnon-chat/reveil")
    static var file: URL { dir.appendingPathComponent("modele.json") }
    static var exists: Bool { load() != nil }

    static func load() -> WakeModel? {
        guard let d = try? Data(contentsOf: file), let m = try? JSONDecoder().decode(WakeModel.self, from: d), m.examples.count >= 3 else { return nil }
        return m
    }
    func save() throws {
        try FileManager.default.createDirectory(at: Self.dir, withIntermediateDirectories: true)
        try JSONEncoder().encode(self).write(to: Self.file, options: .atomic)
    }
    static func remove() { try? FileManager.default.removeItem(at: dir) }

    /// Le seuil vient de la distance entre les exemples eux-mêmes, avec de la marge
    /// pour les jours où la voix change un peu.
    init?(examples: [WakeExample]) {
        guard examples.count >= 3 else { return nil }
        var costs: [Float] = []
        for i in examples.indices {
            for j in examples.indices where i != j {
                let f = WakeFeatures.floor(examples[i].noise, examples[j].noise)
                costs.append(WakeFeatures.cost(template: examples[i].features(floor: f), against: examples[j].features(floor: f), tail: 6))
            }
        }
        let mean = costs.reduce(0, +) / Float(costs.count)
        let sd = sqrt(costs.map { ($0 - mean) * ($0 - mean) }.reduce(0, +) / Float(costs.count))
        self.examples = examples
        self.threshold = max(mean + 4 * sd, costs.max()! * 1.35)
        self.createdAt = Date()
    }

    var longest: Int { examples.map(\.mel.count).max() ?? 0 }

    /// Les deux exemples les plus proches doivent s'accorder : un seul qui ressemble par hasard ne suffit pas.
    func score(_ window: [[Float]], noise: [Float], tail: Int) -> Float {
        let c = examples.map { ex -> Float in
            let f = WakeFeatures.floor(ex.noise, noise)
            return WakeFeatures.cost(template: ex.features(floor: f), against: window.map { WakeFeatures.mfcc($0, floor: f) }, tail: tail)
        }.sorted()
        return c.count >= 2 ? (c[0] + c[1]) / 2 : c[0]
    }
}

/// Niveau du bruit de fond : le plus calme des 2 dernières secondes.
/// Les trames de silence numérique (micro qui démarre) ne comptent pas.
struct NoiseLevel {
    private var recent: [Float] = []
    private(set) var db: Float = -60
    mutating func add(_ x: Float) {
        guard x > -100 else { return }
        recent.append(x)
        if recent.count > 200 { recent.removeFirst() }
        db = recent.min()!
    }
}

/// Convertit les morceaux du micro (n'importe quel format) en 16 kHz mono.
final class Resampler16k {
    private var converter: AVAudioConverter?
    private var format: AVAudioFormat?
    private let target = AVAudioFormat(commonFormat: .pcmFormatFloat32, sampleRate: WakeFeatures.rate, channels: 1, interleaved: false)!

    func convert(_ buffer: AVAudioPCMBuffer) -> [Float] {
        if converter == nil || format != buffer.format {
            converter = AVAudioConverter(from: buffer.format, to: target)
            format = buffer.format
        }
        guard let converter, buffer.frameLength > 0 else { return [] }
        let cap = AVAudioFrameCount(Double(buffer.frameLength) * WakeFeatures.rate / buffer.format.sampleRate) + 32
        guard let out = AVAudioPCMBuffer(pcmFormat: target, frameCapacity: cap) else { return [] }
        var given = false
        var err: NSError?
        converter.convert(to: out, error: &err) { _, status in
            if given { status.pointee = .noDataNow; return nil }
            given = true; status.pointee = .haveData; return buffer
        }
        guard err == nil, let ch = out.floatChannelData?[0] else { return [] }
        return Array(UnsafeBufferPointer(start: ch, count: Int(out.frameLength)))
    }
}

/// Écoute le flux du micro et appelle `onWake` dès qu'il ressemble assez aux exemples.
final class WakeSpotter {
    var onWake: (() -> Void)?
    private var model: WakeModel?
    private let queue = DispatchQueue(label: "pom.wakespotter", qos: .userInitiated)
    private let resampler = Resampler16k()
    private var pending: [Float] = []
    private var mels: [[Float]] = []
    private var dbs: [Float] = []
    private var noise: [Float]?         // bruit de fond par bande, suivi en continu
    private var level = NoiseLevel()
    private var sinceCheck = 0
    private var quiet = 0               // trames à ignorer après un réveil
    private var maxLen = 0
    /// Lu depuis le fil du micro : on ne touche pas au modèle là-bas.
    private(set) var enabled = false

    init(model: WakeModel? = WakeModel.load()) { use(model) }

    /// Relit le calibrage (après un nouveau calibrage, ou s'il a été effacé).
    func reload() { use(WakeModel.load()) }

    private func use(_ m: WakeModel?) {
        enabled = m != nil
        queue.async {
            self.model = m
            self.maxLen = Int(Double(m?.longest ?? 0) * 1.6) + 10
            self.mels.removeAll(); self.dbs.removeAll(); self.pending.removeAll()
        }
    }

    /// Appelé depuis le tap du micro.
    func feed(_ buffer: AVAudioPCMBuffer) {
        guard enabled else { return }
        let samples = resampler.convert(buffer)
        guard !samples.isEmpty else { return }
        queue.async { self.push(samples) }
    }

    /// Même chose, pour des échantillons déjà à 16 kHz.
    func feed16k(_ samples: [Float]) { queue.sync { self.push(samples) } }

    private func push(_ samples: [Float]) {
        guard let model else { return }
        pending += samples
        var used = 0
        pending.withUnsafeBufferPointer { p in
            while used + WakeFeatures.frame <= p.count {
                let f = WakeFeatures.analyze(UnsafeBufferPointer(rebasing: p[used..<(used + WakeFeatures.frame)]))
                mels.append(f.mel); dbs.append(f.db)
                level.add(f.db)
                // Couleur du bruit, bande par bande : moyenne des trames calmes, comme au calibrage.
                if f.db > -100, f.db < level.db + 6 {
                    if var n = noise {
                        for b in n.indices { n[b] += (f.mel[b] - n[b]) * 0.05 }
                        noise = n
                    } else { noise = f.mel }
                }
                used += WakeFeatures.hop
            }
        }
        pending.removeFirst(used)
        if mels.count > maxLen { mels.removeFirst(mels.count - maxLen); dbs.removeFirst(dbs.count - maxLen) }
        sinceCheck += used / WakeFeatures.hop
        guard sinceCheck >= 5 else { return }          // une vérification toutes les 50 ms
        let tail = sinceCheck
        sinceCheck = 0
        if quiet > 0 { quiet -= tail; return }
        guard mels.count >= maxLen / 2, let noise else { return }
        // Quelqu'un vient de parler ? (la fin de la fenêtre doit être au-dessus du bruit)
        guard let loud = dbs.suffix(40).max(), loud - level.db > 12 else { return }
        if model.score(mels, noise: noise, tail: tail) < model.threshold {
            quiet = 120                                // 1,2 s sans nouveau réveil
            mels.removeAll(); dbs.removeAll()
            DispatchQueue.main.async { self.onWake?() }
        }
    }
}
