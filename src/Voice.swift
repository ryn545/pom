import Cocoa
import AVFoundation
import Combine

/// La bouche de Pom pendant qu'il parle. À part de `Mood` : elle change 30 fois par seconde et ne
/// doit redessiner que le personnage, pas toute la carte.
final class PomLips: ObservableObject {
    static let shared = PomLips()

    struct Shape: Equatable {
        var open = 0.0      // 0 fermée, 1 grande ouverte
        var wide = 0.5      // 0 arrondie (« ou »), 1 étirée (« i »)
        var t = 0.0         // secondes depuis le début de la lecture

        /// Ses yeux suivent les lignes de sa réponse, au-dessus ou au-dessous de lui.
        func gaze(below: Bool) -> CGSize {
            let p = t.truncatingRemainder(dividingBy: 2.2)
            let x = p < 1.9 ? -4.5 + 9 * p / 1.9 : 4.5 - 9 * (p - 1.9) / 0.3
            return CGSize(width: x, height: below ? 3 : -3)
        }
    }

    /// `nil` quand il ne parle pas.
    @Published var shape: Shape?

    /// Une forme de bouche à partir d'un instant de la lecture.
    struct Viseme: Equatable { let start: Double; let open: Double; let wide: Double }

    /// Lettres lues et leur instant → formes de bouche. Les indications entre crochets ne se prononcent pas.
    static func visemes(_ chars: [String], _ starts: [Double]) -> [Viseme] {
        let letters = chars.map { $0.folding(options: [.diacriticInsensitive, .caseInsensitive], locale: nil) }
        var out: [Viseme] = [], tag = false
        for (i, c) in letters.enumerated() where i < starts.count {
            if c == "[" { tag = true }
            defer { if c == "]" { tag = false } }
            let next = i + 1 < letters.count ? letters[i + 1] : ""
            let (open, wide): (Double, Double)
            switch c {
            case _ where tag: (open, wide) = (0, 0.5)
            case "a" where next == "u", "e" where next == "a" || next == "u": (open, wide) = (0.6, 0.15)
            case "a": (open, wide) = (1, 0.6)
            case "e": (open, wide) = (0.65, 0.75)
            case "i", "y": (open, wide) = (0.4, 1)
            case "o", "œ": (open, wide) = (0.7, 0.1)
            case "u", "w": (open, wide) = (0.45, 0)
            case "m", "b", "p": (open, wide) = (0, 0.5)
            case "f", "v": (open, wide) = (0.15, 0.6)
            case _ where c.rangeOfCharacter(from: .alphanumerics) != nil: (open, wide) = (0.35, 0.6)
            default: (open, wide) = (0, 0.5)
            }
            out.append(Viseme(start: starts[i], open: open, wide: wide))
        }
        return out
    }

    /// Bouche à l'instant `t` : la lettre donne la forme, le volume (en dB) la ferme dans les silences.
    static func shape(at t: Double, db: Double, visemes: [Viseme], from last: Shape) -> Shape {
        let level = max(0, min(1, (db + 42) / 24))
        let v = visemes.last { $0.start <= t + 0.04 }
        let open = v.map { $0.open * level } ?? level * level, wide = v?.wide ?? 0.5
        return Shape(open: last.open + (open - last.open) * 0.55, wide: last.wide + (wide - last.wide) * 0.45, t: t)
    }
}

/// Voix de Pom (ElevenLabs) : lit ses réponses à voix haute. Éteinte tant qu'on ne l'allume pas.
/// La clé vit dans le trousseau du Mac ; elle n'est ni affichée ni écrite dans un journal.
final class PomVoice: NSObject, AVAudioPlayerDelegate {
    static let voiceID = "bIHbv24MWmeRgasZH58o"      // Will : jeune et décontracté
    static let model = "eleven_v4"
    /// Si le compte n'a pas accès au premier : moins expressif, et il lirait les indications entre crochets.
    static let backupModel = "eleven_multilingual_v2"
    /// Chaque caractère lu est décompté des crédits : une longue réponse est coupée à la fin d'une phrase.
    static let maxChars = 1200

    /// Vrai de la demande à ElevenLabs jusqu'à la fin de la lecture.
    var onSpeaking: ((Bool) -> Void)?
    var onError: ((String) -> Void)?

    private var player: AVAudioPlayer?
    private var request: URLSessionDataTask?
    private var finished: (() -> Void)?
    private var started: (() -> Void)?
    private var useBackup = false
    private var visemes: [PomLips.Viseme] = []
    private var lipTimer: Timer?
    private var generation = 0
    private(set) var speaking = false { didSet { if speaking != oldValue { onSpeaking?(speaking) } } }

    var on: Bool {
        get { UserDefaults.standard.bool(forKey: "voiceOn") }
        set { UserDefaults.standard.set(newValue, forKey: "voiceOn"); if !newValue { stop() } }
    }

    /// `start` est appelé une seule fois, quand sa voix part (ou s'il ne peut pas parler, si elle tarde
    /// ou si on la coupe) : c'est le moment de montrer la réponse.
    /// `done` est appelé après la lecture, ou aussitôt si rien n'a pu être lu ; jamais si on coupe la voix.
    func speak(_ text: String, tone: String? = nil, start: @escaping () -> Void = {}, done: @escaping () -> Void = {}) {
        stop()
        started = start
        let spoken = Self.speakable(text)
        guard on, !spoken.isEmpty else { begin(); done(); return }
        guard let key = PomVoiceKey.read() else { begin(); onError?("Il me manque ta clé ElevenLabs"); done(); return }
        generation += 1
        let mine = generation
        finished = done
        speaking = true
        DispatchQueue.main.asyncAfter(deadline: .now() + 5) { [weak self] in
            if let self, self.generation == mine { self.begin() }
        }
        fetch(spoken, tone: tone, key: key, mine: mine)
    }

    private func fetch(_ spoken: String, tone: String?, key: String, mine: Int) {
        let model = useBackup ? Self.backupModel : Self.model
        let text = useBackup ? spoken : (tone.map { "[\($0)] " } ?? "") + spoken
        request = URLSession.shared.dataTask(with: Self.makeRequest(text, model: model, key: key)) { [weak self] data, resp, _ in
            DispatchQueue.main.async {
                guard let self, self.generation == mine else { return }   // coupée entre-temps
                let code = (resp as? HTTPURLResponse)?.statusCode ?? 0
                if [400, 403, 404, 422].contains(code), !self.useBackup {
                    self.useBackup = true
                    self.fetch(spoken, tone: nil, key: key, mine: mine); return
                }
                guard code == 200, let data, let (audio, visemes) = Self.decode(data),
                      let p = try? AVAudioPlayer(data: audio) else {
                    self.begin()
                    self.onError?(Self.message(code: code, body: data))
                    self.end(); return
                }
                p.delegate = self
                p.isMeteringEnabled = true
                self.player = p
                self.visemes = visemes
                self.begin()
                if p.play() { self.moveLips() } else { self.end() }
            }
        }
        request?.resume()
    }

    private func begin() {
        let s = started
        started = nil
        s?()
    }

    /// La bouche suit ce qu'on entend, jusqu'à la fin de la lecture.
    private func moveLips() {
        PomLips.shared.shape = PomLips.Shape()
        let timer = Timer(timeInterval: 1.0 / 30, repeats: true) { [weak self] _ in
            guard let self, let p = self.player, let last = PomLips.shared.shape else { return }
            p.updateMeters()
            PomLips.shared.shape = PomLips.shape(at: p.currentTime, db: Double(p.averagePower(forChannel: 0)),
                                                 visemes: self.visemes, from: last)
        }
        RunLoop.main.add(timer, forMode: .common)
        lipTimer = timer
    }

    /// Coupe la voix tout de suite.
    func stop() {
        begin()
        generation += 1
        lipTimer?.invalidate(); lipTimer = nil
        if PomLips.shared.shape != nil { PomLips.shared.shape = nil }
        finished = nil
        request?.cancel(); request = nil
        player?.stop(); player = nil
        speaking = false
    }

    private func end() {
        let f = finished
        stop()
        f?()
    }

    func audioPlayerDidFinishPlaying(_ p: AVAudioPlayer, successfully flag: Bool) {
        DispatchQueue.main.async { if p === self.player { self.end() } }
    }

    static func makeRequest(_ text: String, model: String, key: String) -> URLRequest {
        var r = URLRequest(url: URL(string: "https://api.elevenlabs.io/v1/text-to-speech/\(voiceID)/with-timestamps?output_format=mp3_44100_128")!)
        r.httpMethod = "POST"
        r.timeoutInterval = 45
        r.setValue(key, forHTTPHeaderField: "xi-api-key")
        r.setValue("application/json", forHTTPHeaderField: "Content-Type")
        r.httpBody = try? JSONSerialization.data(withJSONObject: ["text": text, "model_id": model])
        return r
    }

    /// Le son et, lettre par lettre, l'instant où chacune est dite.
    static func decode(_ body: Data) -> (Data, [PomLips.Viseme])? {
        guard let json = try? JSONSerialization.jsonObject(with: body) as? [String: Any],
              let audio = (json["audio_base64"] as? String).flatMap({ Data(base64Encoded: $0) }) else { return nil }
        let a = json["alignment"] as? [String: Any]
        return (audio, PomLips.visemes(a?["characters"] as? [String] ?? [],
                                       a?["character_start_times_seconds"] as? [Double] ?? []))
    }

    static func message(code: Int, body: Data?) -> String {
        let json = body.flatMap { try? JSONSerialization.jsonObject(with: $0) } as? [String: Any]
        let status = (json?["detail"] as? [String: Any])?["status"] as? String ?? ""
        if status == "quota_exceeded" { return "Plus de crédits ElevenLabs" }
        if status == "invalid_api_key" || code == 401 { return "ElevenLabs refuse ta clé" }
        if code == 0 { return "Je n'arrive pas à joindre ElevenLabs" }
        return "Ma voix n'a pas marché (erreur \(code))"
    }

    /// Ce qui se dit : sans blocs de code, liens ni marques de mise en forme.
    static func speakable(_ text: String) -> String {
        var t = text
        func sub(_ p: String, _ r: String) { t = t.replacingOccurrences(of: p, with: r, options: .regularExpression) }
        sub("(?s)```.*?(```|$)", " ")
        sub(#"!?\[([^\]]*)\]\([^)]*\)"#, "$1")
        sub(#"https?://\S+"#, "")
        sub(#"(?m)^\s*(#{1,6}\s+|[-*•+]\s+|>\s*)"#, "")
        sub(#"(?m)^\s*([-*_]{3,}|[|:\- ]{3,})\s*$"#, "")
        sub(#"[*`|]|__"#, "")
        sub(#"[ \t]+"#, " ")
        sub(#"\s*\n\s*"#, "\n")
        t = t.trimmingCharacters(in: .whitespacesAndNewlines)
        guard t.count > maxChars else { return t }
        let head = String(t.prefix(maxChars))
        if let r = head.range(of: #"(?s)^.*[.!?…\n]"#, options: .regularExpression) {
            return String(head[r]).trimmingCharacters(in: .whitespacesAndNewlines)
        }
        return head
    }

    static func selftest() -> Bool {
        var ok = true
        func check(_ c: Bool, _ name: String) { if !c { ok = false; print("ÉCHEC : \(name)") } }
        check(speakable("## Titre\n- **un** `deux`\n- [lien](https://a.b)\n```swift\nlet x = 1\n```\nFin.") == "Titre\nun deux\nlien\nFin.", "mise en forme")
        check(speakable("```\nque du code\n```").isEmpty, "code seul")
        check(speakable("2 - 1 = 1, snake_case") == "2 - 1 = 1, snake_case", "texte intact")
        let long = speakable(String(repeating: "Une phrase. ", count: 300))
        check(long.count <= maxChars && long.hasSuffix("."), "coupe en fin de phrase")
        let r = makeRequest("é \"a\"", model: model, key: "k")
        let body = r.httpBody.flatMap { try? JSONSerialization.jsonObject(with: $0) } as? [String: String]
        check(r.httpMethod == "POST" && r.value(forHTTPHeaderField: "xi-api-key") == "k"
              && body == ["text": "é \"a\"", "model_id": model], "requête")
        check(message(code: 401, body: Data(#"{"detail":{"status":"quota_exceeded"}}"#.utf8)) == "Plus de crédits ElevenLabs", "crédits")
        check(message(code: 401, body: Data(#"{"detail":{"status":"invalid_api_key"}}"#.utf8)) == "ElevenLabs refuse ta clé", "clé refusée")
        let reply = #"{"audio_base64":"QUJD","alignment":{"characters":["[","a","]","B","à","!"],"character_start_times_seconds":[0,0,0,0,0.1,0.3]}}"#
        let d = decode(Data(reply.utf8))
        check(d?.0 == Data("ABC".utf8) && d?.1.map(\.open) == [0, 0, 0, 0, 1, 0], "lettres et bouche")
        check(decode(Data(#"{"audio_base64":"QUJD","alignment":null}"#.utf8))?.1.isEmpty == true, "son sans les lettres")
        func mouth(_ t: Double, _ db: Double) -> Double {
            (0..<10).reduce(PomLips.Shape()) { last, _ in PomLips.shape(at: t, db: db, visemes: d?.1 ?? [], from: last) }.open
        }
        check(mouth(0.15, -12) > 0.9 && mouth(0.15, -60) < 0.01 && mouth(0.35, -12) < 0.01, "bouche ouverte ou fermée")
        var shown = 0
        let v = PomVoice()
        v.speak("", start: { shown += 1 }); v.stop()
        check(shown == 1, "réponse montrée une fois")
        let s = "local.compagnon.selftest", k = "sk_test_0123456789abcdef"
        check(!PomVoiceKey.save("a b\" -w", service: s), "clé mal formée")
        check(PomVoiceKey.save(k, service: s) && PomVoiceKey.load(service: s) == k, "trousseau")
        PomVoiceKey.delete(service: s)
        check(PomVoiceKey.load(service: s) == nil, "effacement")
        print(ok ? "voix : tout est bon" : "voix : à corriger")
        return ok
    }
}

/// Clé ElevenLabs dans le trousseau, via l'outil `security` d'Apple : l'app n'étant pas signée par un
/// compte développeur, un accès direct ferait redemander le mot de passe du Mac à chaque mise à jour.
enum PomVoiceKey {
    static let service = "local.compagnon.elevenlabs"
    private static var cached: String?

    static func read() -> String? {
        if cached == nil { cached = load(service: service) }
        return cached
    }
    static func set(_ key: String) -> Bool {
        guard save(key, service: service) else { return false }
        cached = key
        return true
    }
    static func clear() { cached = nil; delete(service: service) }

    static func save(_ key: String, service: String) -> Bool {
        // Le format est vérifié avant : rien d'autre qu'une clé ne peut entrer dans la commande.
        guard key.range(of: "^[A-Za-z0-9_-]{16,200}$", options: .regularExpression) != nil else { return false }
        // Par l'entrée standard, pour que la clé n'apparaisse pas dans la liste des processus.
        _ = run(["-i"], input: "add-generic-password -U -a pom -s \(service) -w \(key)\n")
        return load(service: service) == key
    }
    static func load(service: String) -> String? {
        let out = run(["find-generic-password", "-a", "pom", "-s", service, "-w"])
        return out.isEmpty ? nil : out
    }
    static func delete(service: String) { _ = run(["delete-generic-password", "-a", "pom", "-s", service]) }

    private static func run(_ args: [String], input: String? = nil) -> String {
        let p = Process(), out = Pipe(), inp = Pipe()
        p.executableURL = URL(fileURLWithPath: "/usr/bin/security")
        p.arguments = args
        p.standardOutput = out
        p.standardError = FileHandle.nullDevice
        p.standardInput = inp
        do { try p.run() } catch { return "" }
        if let input { inp.fileHandleForWriting.write(Data(input.utf8)) }
        try? inp.fileHandleForWriting.close()
        let data = out.fileHandleForReading.readDataToEndOfFile()
        p.waitUntilExit()
        return p.terminationStatus == 0 ? String(decoding: data, as: UTF8.self).trimmingCharacters(in: .whitespacesAndNewlines) : ""
    }
}

extension AppDelegate {
    func setupVoice() {
        voice.onSpeaking = { [weak self] on in self?.mood.speaking = on }
        voice.onError = { [weak self] text in self?.say(text, for: 4) }
    }

    /// Lecture à voix haute et clé, dans les deux menus de Pom.
    func addSpeechItems(to menu: NSMenu) {
        let read = NSMenuItem(title: "Lire ses réponses à voix haute", action: #selector(toggleVoice), keyEquivalent: "")
        read.target = self
        read.state = voice.on ? .on : .off
        read.toolTip = "Le texte de la réponse est envoyé à ElevenLabs et consomme tes crédits."
        menu.addItem(read)
        let key = NSMenuItem(title: "Clé ElevenLabs…", action: #selector(askVoiceKey), keyEquivalent: "")
        key.target = self
        menu.addItem(key)
    }

    @objc func toggleVoice() {
        if voice.on { voice.on = false; say("Je ne lis plus mes réponses", for: 3); return }
        if PomVoiceKey.read() == nil {
            askVoiceKey()
            guard PomVoiceKey.read() != nil else { return }
        }
        voice.on = true
        say("Je lirai mes réponses à voix haute", for: 3)
    }

    @objc func askVoiceKey() {
        let has = PomVoiceKey.read() != nil
        let alert = NSAlert()
        alert.messageText = has ? "Changer la clé ElevenLabs ?" : "Ta clé ElevenLabs"
        alert.informativeText = "Colle la clé créée sur elevenlabs.io. Elle reste dans le trousseau de ton Mac. Chaque réponse lue est envoyée à ElevenLabs et consomme tes crédits."
        let field = NSSecureTextField(frame: NSRect(x: 0, y: 0, width: 260, height: 24))
        field.placeholderString = "Clé API"
        alert.accessoryView = field
        alert.addButton(withTitle: "Enregistrer")
        alert.addButton(withTitle: "Annuler")
        if has { alert.addButton(withTitle: "Effacer la clé") }
        alert.window.initialFirstResponder = field
        NSApp.activate(ignoringOtherApps: true)
        switch alert.runModal() {
        case .alertFirstButtonReturn:
            let ok = PomVoiceKey.set(field.stringValue.trimmingCharacters(in: .whitespacesAndNewlines))
            say(ok ? "Clé enregistrée" : "Cette clé n'a pas le bon format", for: 3)
        case .alertThirdButtonReturn:
            PomVoiceKey.clear()
            voice.on = false
            say("Clé effacée", for: 3)
        default: break
        }
    }
}
