import AppKit
import SwiftUI

// MARK: - Artefacts du compte Claude

/// Un artefact du compte Claude : à soi ou partagé avec soi.
struct PomArtifact: Identifiable, Codable, Hashable {
    let id: String          // l'identifiant de l'adresse claude.ai/artifact/…
    let title: String
    let mine: Bool
    let doc: Bool           // document Claude Docs (son texte ne se lit que dans Claude)
    let updated: String?    // AAAA-MM-JJ
    var url: URL { URL(string: "https://claude.ai/artifact/\(id)")! }
}

/// Liste, ouvre et lit les artefacts avec l'outil « Artifact » du programme claude de l'app Claude,
/// connecté au compte. Un garde-fou n'autorise que la liste et la lecture : rien n'est publié ni effacé.
enum PomArtifacts {
    private static let home = FileManager.default.homeDirectoryForCurrentUser
    private static let cache = home.appendingPathComponent(".claude/compagnon-artifacts.json")
    static let readDir = home.appendingPathComponent(".claude/compagnon-chat/artefacts")

    /// Dernière liste connue, affichée tout de suite en attendant la nouvelle.
    static func cached() -> [PomArtifact] {
        guard let d = try? Data(contentsOf: cache) else { return [] }
        return (try? JSONDecoder().decode([PomArtifact].self, from: d)) ?? []
    }

    /// Refuse tout appel de l'outil qui ne serait ni une liste ni une lecture.
    private static var guardSettings: String {
        let cmd = #"/usr/bin/grep -qE "\"action\": ?\"(list|read)\"" && exit 0; echo "Pom ne fait que lister et lire les artefacts." >&2; exit 2"#
        let s: [String: Any] = ["hooks": ["PreToolUse": [["matcher": "Artifact", "hooks": [["type": "command", "command": cmd]]]]]]
        let d = (try? JSONSerialization.data(withJSONObject: s)) ?? Data()
        return String(decoding: d, as: UTF8.self)
    }

    /// Fait un seul appel de l'outil et renvoie son résultat brut (le texte de l'outil, pas celui du modèle).
    private static func call(_ input: [String: Any], done: @escaping (String?) -> Void) {
        callOnce(input) { r in if let r { done(r) } else { callOnce(input, done: done) } }
    }

    private static func callOnce(_ input: [String: Any], done: @escaping (String?) -> Void) {
        guard let bin = PomChat().binary,
              let json = try? JSONSerialization.data(withJSONObject: input) else { done(nil); return }
        let prompt = "Appelle une seule fois l'outil Artifact avec exactement ces paramètres : \(String(decoding: json, as: UTF8.self)). Puis réponds seulement OK."
        // Dossier neutre : sous ~/.claude, le programme prendrait ~/.claude/CLAUDE.md pour des consignes.
        let dir = FileManager.default.temporaryDirectory.appendingPathComponent("pom-artefacts")
        try? FileManager.default.createDirectory(at: dir, withIntermediateDirectories: true)
        let p = Process()
        p.executableURL = URL(fileURLWithPath: bin)
        p.arguments = ["-p", prompt, "--model", "haiku",
                       "--tools", "Artifact", "--allowedTools", "Artifact",
                       "--strict-mcp-config", "--setting-sources", "project", "--settings", guardSettings,
                       "--system-prompt", "Tu relaies un seul appel d'outil. Appelle l'outil Artifact avec les paramètres demandés, une seule fois, puis réponds OK. N'appelle rien d'autre.",
                       "--no-session-persistence", "--max-turns", "3",
                       "--output-format", "stream-json", "--verbose"]
        p.currentDirectoryURL = dir
        let user = NSUserName()
        p.environment = ["HOME": home.path, "USER": user, "LOGNAME": user, "PATH": "/usr/bin:/bin:/usr/sbin:/sbin", "LANG": "fr_FR.UTF-8",
                         // Sans ce point d'entrée, le CLI ne charge pas son outil Artifact.
                         "CLAUDE_CODE_ENTRYPOINT": "claude-desktop"]
        let out = Pipe()
        p.standardOutput = out
        p.standardInput = FileHandle.nullDevice
        p.standardError = FileHandle.nullDevice
        DispatchQueue.global(qos: .userInitiated).async {
            do { try p.run() } catch { DispatchQueue.main.async { done(nil) }; return }
            let watchdog = DispatchWorkItem { if p.isRunning { p.terminate() } }
            DispatchQueue.global().asyncAfter(deadline: .now() + 90, execute: watchdog)
            let data = out.fileHandleForReading.readDataToEndOfFile()
            p.waitUntilExit()
            watchdog.cancel()
            let result = toolResult(data)
            DispatchQueue.main.async { done(result) }
        }
    }

    /// Le texte du premier résultat de l'outil Artifact dans la sortie stream-json.
    static func toolResult(_ data: Data) -> String? {
        for line in String(decoding: data, as: UTF8.self).split(separator: "\n") {
            guard let j = (try? JSONSerialization.jsonObject(with: Data(line.utf8))) as? [String: Any],
                  j["type"] as? String == "user",
                  let content = (j["message"] as? [String: Any])?["content"] as? [[String: Any]] else { continue }
            for c in content where c["type"] as? String == "tool_result" {
                if c["is_error"] as? Bool == true { return nil }
                if let s = c["content"] as? String { return s }
                if let parts = c["content"] as? [[String: Any]] {
                    return parts.compactMap { $0["text"] as? String }.joined(separator: "\n")
                }
            }
        }
        return nil
    }

    /// Lit les lignes « - (mine, web page…) Titre — https://claude.ai/artifact/ID — updated 2026-12-13 — … ».
    static func parse(_ text: String) -> [PomArtifact] {
        let marker = " — https://claude.ai/artifact/"
        var list: [PomArtifact] = []
        for raw in text.split(separator: "\n") {
            let line = String(raw)
            guard line.hasPrefix("- ("), let close = line.range(of: ") "),
                  let link = line.range(of: marker, range: close.upperBound..<line.endIndex) else { continue }
            let tags = line[line.index(line.startIndex, offsetBy: 3)..<close.lowerBound].lowercased()
            let title = String(line[close.upperBound..<link.lowerBound]).trimmingCharacters(in: .whitespaces)
            let rest = line[link.upperBound...]
            let id = String(rest.prefix { $0.isLetter || $0.isNumber })
            guard !id.isEmpty else { continue }
            var updated: String?
            if let u = rest.range(of: "updated ") { updated = String(rest[u.upperBound...].prefix(10)) }
            list.append(PomArtifact(id: id, title: title.isEmpty ? "Sans titre" : title,
                                    mine: tags.hasPrefix("mine"), doc: tags.contains("docs") && !tags.contains("not a doc"),
                                    updated: updated))
        }
        return list
    }

    /// Les artefacts du compte : les siens d'abord, puis ceux partagés avec lui.
    static func list(done: @escaping ([PomArtifact]?) -> Void) {
        call(["action": "list", "scope": "all", "limit": 200]) { text in
            guard let text else { done(nil); return }
            let list = parse(text)
            if let d = try? JSONEncoder().encode(list) { try? d.write(to: cache, options: .atomic) }
            done(list)
        }
    }

    /// Récupère la page de l'artefact et la range dans ~/.claude/compagnon-chat/artefacts, où Pom peut la lire.
    static func fetch(_ a: PomArtifact, done: @escaping (URL?) -> Void) {
        call(["action": "read", "url": a.url.absoluteString, "path": "index.html"]) { text in
            guard let text, let saved = savedPath(text) else { done(nil); return }
            let fm = FileManager.default
            try? fm.createDirectory(at: readDir, withIntermediateDirectories: true)
            let dest = readDir.appendingPathComponent("\(a.id).html")
            try? fm.removeItem(at: dest)
            do { try fm.copyItem(at: URL(fileURLWithPath: saved), to: dest); done(dest) } catch { done(nil) }
        }
    }

    /// Le chemin donné par « File saved: "…" » dans le résultat d'une lecture.
    static func savedPath(_ text: String) -> String? {
        guard let r = text.range(of: #"saved: ""#) else { return nil }
        let tail = text[r.upperBound...]
        guard let end = tail.firstIndex(of: "\"") else { return nil }
        let path = String(tail[..<end])
        return FileManager.default.fileExists(atPath: path) ? path : nil
    }

    /// Ouvre l'artefact sur claude.ai.
    static func open(_ a: PomArtifact) { NSWorkspace.shared.open(a.url) }
}

/// Une ligne de la liste des artefacts.
struct ArtifactRow: View {
    let artifact: PomArtifact
    let action: () -> Void
    @State private var hover = false
    private static let parser: DateFormatter = {
        let f = DateFormatter(); f.locale = Locale(identifier: "en_US_POSIX"); f.dateFormat = "yyyy-MM-dd"; return f
    }()
    private static let shown: DateFormatter = {
        let f = DateFormatter(); f.locale = Locale(identifier: "fr_FR"); f.setLocalizedDateFormatFromTemplate("d MMM"); return f
    }()

    private var detail: String {
        var s = artifact.mine ? "À vous" : "Partagé avec vous"
        if artifact.doc { s += " · document" }
        if let u = artifact.updated, let d = Self.parser.date(from: u) { s += " · modifié le \(Self.shown.string(from: d))" }
        return s
    }

    var body: some View {
        Button(action: action) {
            HStack(spacing: 8) {
                Image(systemName: artifact.doc ? "doc.text" : artifact.mine ? "square.on.square" : "person.2")
                    .font(.system(size: 9.5, weight: .semibold)).foregroundStyle(.secondary)
                    .frame(width: 20, height: 20)
                    .background(Circle().fill(Color.primary.opacity(0.06)))
                VStack(alignment: .leading, spacing: 1) {
                    Text(artifact.title).font(.system(size: 12, weight: .semibold, design: .rounded)).lineLimit(1)
                    Text(detail).font(.system(size: 10.5, design: .rounded)).foregroundStyle(.secondary).lineLimit(1)
                }
                Spacer(minLength: 4)
                Image(systemName: "arrow.up.right").font(.system(size: 9.5, weight: .semibold)).foregroundStyle(.tertiary)
                    .opacity(hover ? 1 : 0)
            }
            .padding(.horizontal, 7).padding(.vertical, 5)
            .background(RoundedRectangle(cornerRadius: 9, style: .continuous)
                .fill(Color.primary.opacity(hover ? 0.07 : 0)))
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .onHover { h in withAnimation(.easeOut(duration: 0.15)) { hover = h } }
        .help("Ouvrir « \(artifact.title) » sur claude.ai")
    }
}
