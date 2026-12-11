import Foundation

// MARK: - Historique de l'app Claude
//
// Chat : l'app Claude garde sur le Mac la liste de tes discussions (titre, date), dans le cache de sa page claude.ai
// (IndexedDB de Chromium : fichiers LevelDB, valeurs compressées en Snappy et écrites au format de V8).
// Code : chaque session de l'onglet Code a son petit fichier JSON (titre, dossier, dernière activité).
// Pom ne fait que lire ces fichiers : rien n'est envoyé ni modifié.

enum AppHistory {
    private static let support = FileManager.default.homeDirectoryForCurrentUser
        .appendingPathComponent("Library/Application Support/Claude")
    private static let iso: ISO8601DateFormatter = {
        let f = ISO8601DateFormatter(); f.formatOptions = [.withInternetDateTime, .withFractionalSeconds]; return f
    }()
    private static let isoShort = ISO8601DateFormatter()

    /// Sessions de l'onglet Code (les plus récentes d'abord, sans les archivées).
    static func codeSessions(limit: Int = 80) -> [PomConversation] {
        let root = support.appendingPathComponent("claude-code-sessions")
        let files = FileManager.default.enumerator(at: root, includingPropertiesForKeys: nil)?
            .compactMap { $0 as? URL }.filter { $0.lastPathComponent.hasPrefix("local_") && $0.pathExtension == "json" } ?? []
        var list: [PomConversation] = []
        for f in files {
            guard let d = try? Data(contentsOf: f),
                  let j = try? JSONSerialization.jsonObject(with: d) as? [String: Any],
                  let sid = j["sessionId"] as? String,
                  j["isArchived"] as? Bool != true else { continue }
            let title = (j["title"] as? String).flatMap { $0.isEmpty ? nil : $0 } ?? "Session sans titre"
            let at = ((j["lastActivityAt"] as? Double) ?? (j["createdAt"] as? Double) ?? 0) / 1000
            let folder = ((j["cwd"] as? String) as NSString?)?.lastPathComponent ?? ""
            var c = PomConversation(id: "app-" + sid, kind: "code", session: sid, title: title, at: at, turns: [])
            c.note = folder
            c.fromApp = true
            c.pinned = j["isStarred"] as? Bool == true
            list.append(c)
        }
        return Array(list.sorted { $0.at > $1.at }.prefix(limit))
    }

    /// Sessions Code qui travaillent en ce moment, d'après leurs numéros de session (CLI).
    static func runningSessions(cli ids: Set<String>) -> [PomConversation] {
        guard !ids.isEmpty else { return [] }
        let root = support.appendingPathComponent("claude-code-sessions")
        let files = FileManager.default.enumerator(at: root, includingPropertiesForKeys: nil)?
            .compactMap { $0 as? URL }.filter { $0.lastPathComponent.hasPrefix("local_") && $0.pathExtension == "json" } ?? []
        var list: [PomConversation] = []
        for f in files {
            guard let d = try? Data(contentsOf: f),
                  let j = try? JSONSerialization.jsonObject(with: d) as? [String: Any],
                  let sid = j["sessionId"] as? String else { continue }
            let mine = [sid, j["cliSessionId"] as? String].compactMap { $0 } + ((j["priorCliSessionIds"] as? [String]) ?? [])
            guard mine.contains(where: ids.contains) else { continue }
            let title = (j["title"] as? String).flatMap { $0.isEmpty ? nil : $0 } ?? "Session sans titre"
            let at = ((j["lastActivityAt"] as? Double) ?? (j["createdAt"] as? Double) ?? 0) / 1000
            var c = PomConversation(id: "app-" + sid, kind: "code", session: sid, title: title, at: at, turns: [])
            c.note = ((j["cwd"] as? String) as NSString?)?.lastPathComponent
            c.fromApp = true
            list.append(c)
        }
        return list.sorted { $0.at > $1.at }
    }

    /// Discussions du Chat, telles que l'app les a gardées en cache lors de sa dernière ouverture.
    static func chats() -> [PomConversation] {
        let dir = support.appendingPathComponent("IndexedDB/https_claude.ai_0.indexeddb.leveldb")
        let files = (try? FileManager.default.contentsOfDirectory(at: dir, includingPropertiesForKeys: nil)) ?? []
        var best: (stamp: Double, list: [PomConversation])?
        for f in files {
            guard let data = try? Data(contentsOf: f) else { continue }
            let bytes = [UInt8](data)
            let values: [[UInt8]]
            switch f.pathExtension {
            case "ldb": values = LevelDB.tableValues(bytes)
            case "log": values = LevelDB.logValues(bytes)
            default: continue
            }
            for v in values {
                guard let (stamp, list) = conversationList(v), stamp > (best?.stamp ?? -1) else { continue }
                best = (stamp, list)
            }
        }
        return best?.list ?? []
    }

    /// Lit une valeur du cache : si c'est la liste des conversations, renvoie sa date et son contenu.
    private static func conversationList(_ raw: [UInt8]) -> (Double, [PomConversation])? {
        // Repérage rapide avant tout décodage.
        guard raw.count > 200 else { return nil }
        var body = raw
        if let i = (0..<min(8, raw.count - 3)).first(where: { raw[$0] == 0xFF && raw[$0 + 1] == 0x11 && raw[$0 + 2] == 0x02 }) {
            guard let d = Snappy.decompress(Array(raw[(i + 3)...])) else { return nil }
            body = d
        }
        guard contains(body, Array("conversations_v3".utf8)) else { return nil }
        // En-tête de V8 : 0xFF puis la version, juste avant l'objet.
        guard let start = (0..<min(64, body.count - 2)).first(where: { body[$0] == 0xFF && (13...20).contains(body[$0 + 1]) && body[$0 + 2] == UInt8(ascii: "o") })
        else { return nil }
        var reader = V8Reader(bytes: body, pos: start + 2)
        guard let root = try? reader.value() as? [String: Any] else { return nil }
        let stamp = root["timestamp"] as? Double ?? 0
        var out: [PomConversation] = []
        func walk(_ x: Any) {
            if let o = x as? [String: Any] {
                if o["current_leaf_message_uuid"] != nil, let uuid = o["uuid"] as? String, let name = o["name"] as? String {
                    let date = (o["updated_at"] as? String).flatMap { iso.date(from: $0) ?? isoShort.date(from: $0) }
                    var c = PomConversation(id: "chat-" + uuid, kind: "chat", session: uuid,
                                            title: name.isEmpty ? "Nouvelle discussion" : name,
                                            at: date?.timeIntervalSince1970 ?? 0, turns: [])
                    c.note = (o["summary"] as? String).flatMap { $0.isEmpty ? nil : $0 } ?? "Dans l’app Claude"
                    c.fromApp = true
                    c.pinned = o["is_starred"] as? Bool == true
                    if o["is_temporary"] as? Bool != true, o["is_archived"] as? Bool != true { out.append(c) }
                    return
                }
                o.values.forEach(walk)
            } else if let a = x as? [Any] {
                a.forEach(walk)
            }
        }
        walk(root)
        var seen = Set<String>()
        out = out.filter { seen.insert($0.id).inserted }.sorted { $0.at > $1.at }
        return out.isEmpty ? nil : (stamp, out)
    }

    private static func contains(_ hay: [UInt8], _ needle: [UInt8]) -> Bool {
        guard hay.count >= needle.count, let first = needle.first else { return false }
        var i = 0
        let last = hay.count - needle.count
        while i <= last {
            if hay[i] == first && Array(hay[i..<i + needle.count]) == needle { return true }
            i += 1
        }
        return false
    }
}

// MARK: - LevelDB (lecture seule)

enum LevelDB {
    static func varint(_ b: [UInt8], _ i: inout Int) -> Int? {
        var r = 0, s = 0
        while i < b.count, s < 64 {
            let c = b[i]; i += 1
            r |= Int(c & 0x7F) << s; s += 7
            if c < 0x80 { return r }
        }
        return nil
    }

    private static func block(_ f: [UInt8], _ off: Int, _ size: Int) -> [UInt8]? {
        guard off >= 0, size >= 0, off + size < f.count else { return nil }
        let raw = Array(f[off..<off + size])
        return f[off + size] == 1 ? Snappy.decompress(raw) : raw
    }

    private static func entries(_ blk: [UInt8]) -> [[UInt8]] {
        guard blk.count >= 4 else { return [] }
        let n = Int(blk[blk.count - 4]) | Int(blk[blk.count - 3]) << 8 | Int(blk[blk.count - 2]) << 16 | Int(blk[blk.count - 1]) << 24
        let end = blk.count - 4 - 4 * n
        guard end > 0 else { return [] }
        var i = 0, out: [[UInt8]] = []
        while i < end {
            guard let _ = varint(blk, &i), let ns = varint(blk, &i), let vl = varint(blk, &i),
                  i + ns + vl <= blk.count else { break }
            i += ns
            out.append(Array(blk[i..<i + vl])); i += vl
        }
        return out
    }

    /// Toutes les valeurs d'un fichier .ldb.
    static func tableValues(_ f: [UInt8]) -> [[UInt8]] {
        guard f.count > 48 else { return [] }
        let footer = Array(f[(f.count - 48)...])
        var i = 0
        guard let _ = varint(footer, &i), let _ = varint(footer, &i),
              let io = varint(footer, &i), let isz = varint(footer, &i),
              let index = block(f, io, isz) else { return [] }
        var out: [[UInt8]] = []
        for handle in entries(index) {
            var j = 0
            guard let o = varint(handle, &j), let s = varint(handle, &j), let b = block(f, o, s) else { continue }
            out += entries(b)
        }
        return out
    }

    /// Toutes les valeurs écrites dans le journal .log (les plus récentes).
    static func logValues(_ f: [UInt8]) -> [[UInt8]] {
        var batches: [[UInt8]] = [], cur: [UInt8] = []
        var pos = 0
        while pos + 7 <= f.count {
            let left = 32768 - pos % 32768
            if left < 7 { pos += left; continue }
            let len = Int(f[pos + 4]) | Int(f[pos + 5]) << 8
            let type = f[pos + 6]
            let start = pos + 7
            guard start + len <= f.count else { break }
            if type == 0 && len == 0 { pos += left; continue }
            let payload = f[start..<start + len]
            switch type {
            case 1: batches.append(Array(payload))
            case 2: cur = Array(payload)
            case 3: cur += payload
            case 4: cur += payload; batches.append(cur); cur = []
            default: break
            }
            pos = start + len
        }
        var out: [[UInt8]] = []
        for b in batches {
            guard b.count > 12 else { continue }
            var i = 12
            while i < b.count {
                let tag = b[i]; i += 1
                guard let kl = varint(b, &i), i + kl <= b.count else { break }
                i += kl
                if tag == 1 {
                    guard let vl = varint(b, &i), i + vl <= b.count else { break }
                    out.append(Array(b[i..<i + vl])); i += vl
                } else if tag != 0 { break }
            }
        }
        return out
    }
}

// MARK: - Snappy

enum Snappy {
    static func decompress(_ b: [UInt8]) -> [UInt8]? {
        var i = 0
        guard let n = LevelDB.varint(b, &i), n < 64 << 20 else { return nil }
        var o = [UInt8](); o.reserveCapacity(n)
        while i < b.count {
            let t = b[i]; i += 1
            switch t & 3 {
            case 0:
                var l = Int(t >> 2)
                if l >= 60 {
                    let nb = l - 59
                    guard i + nb <= b.count else { return nil }
                    l = 0
                    for k in 0..<nb { l |= Int(b[i + k]) << (8 * k) }
                    i += nb
                }
                l += 1
                guard i + l <= b.count else { return nil }
                o += b[i..<i + l]; i += l
            default:
                var l = 0, off = 0
                if t & 3 == 1 {
                    guard i < b.count else { return nil }
                    l = Int((t >> 2) & 7) + 4; off = Int(t >> 5) << 8 | Int(b[i]); i += 1
                } else if t & 3 == 2 {
                    guard i + 2 <= b.count else { return nil }
                    l = Int(t >> 2) + 1; off = Int(b[i]) | Int(b[i + 1]) << 8; i += 2
                } else {
                    guard i + 4 <= b.count else { return nil }
                    l = Int(t >> 2) + 1
                    off = Int(b[i]) | Int(b[i + 1]) << 8 | Int(b[i + 2]) << 16 | Int(b[i + 3]) << 24; i += 4
                }
                guard off > 0, off <= o.count else { return nil }
                for _ in 0..<l { o.append(o[o.count - off]) }
            }
        }
        return o.count == n ? o : nil
    }
}

// MARK: - Valeurs écrites par V8 (sous-ensemble utile)

struct V8Reader {
    enum Bad: Error { case format }
    let bytes: [UInt8]
    var pos: Int

    private mutating func byte() throws -> UInt8 {
        guard pos < bytes.count else { throw Bad.format }
        defer { pos += 1 }
        return bytes[pos]
    }
    private mutating func varint() throws -> Int {
        guard let v = LevelDB.varint(bytes, &pos) else { throw Bad.format }
        return v
    }
    private mutating func take(_ n: Int) throws -> ArraySlice<UInt8> {
        guard n >= 0, pos + n <= bytes.count else { throw Bad.format }
        defer { pos += n }
        return bytes[pos..<pos + n]
    }

    mutating func value() throws -> Any {
        while true {
            let tag = try byte()
            switch tag {
            case 0x00, 0xFF: if tag == 0xFF { _ = try byte() }; continue      // remplissage, version
            case UInt8(ascii: "_"), UInt8(ascii: "0"): return NSNull()
            case UInt8(ascii: "T"): return true
            case UInt8(ascii: "F"): return false
            case UInt8(ascii: "I"): let z = try varint(); return Double((z >> 1) ^ -(z & 1))
            case UInt8(ascii: "U"): return Double(try varint())
            case UInt8(ascii: "N"):
                let s = try take(8)
                var v: UInt64 = 0
                for (k, x) in s.enumerated() { v |= UInt64(x) << (8 * UInt64(k)) }
                return Double(bitPattern: v)
            case UInt8(ascii: "D"): _ = try take(8); return NSNull()
            case UInt8(ascii: "\""): let n = try varint(); return String(String.UnicodeScalarView(try take(n).map { Unicode.Scalar($0) }))
            case UInt8(ascii: "S"): let n = try varint(); return String(decoding: try take(n), as: UTF8.self)
            case UInt8(ascii: "c"):
                let n = try varint()
                let s = try take(n)
                var units: [UInt16] = []
                var k = s.startIndex
                while k + 1 < s.endIndex { units.append(UInt16(s[k]) | UInt16(s[k + 1]) << 8); k += 2 }
                return String(decoding: units, as: UTF16.self)
            case UInt8(ascii: "o"):
                var o: [String: Any] = [:]
                while true {
                    if pos < bytes.count && bytes[pos] == UInt8(ascii: "{") { pos += 1; _ = try varint(); return o }
                    let k = try value()
                    let v = try value()
                    o[(k as? String) ?? "\(k)"] = v
                }
            case UInt8(ascii: "A"):
                let n = try varint()
                var a: [Any] = []
                for _ in 0..<n { a.append(try value()) }
                // Propriétés en plus puis fin : '$' nb_propriétés longueur.
                while pos < bytes.count && bytes[pos] != UInt8(ascii: "$") { _ = try value(); _ = try value() }
                pos += 1; _ = try varint(); _ = try varint()
                return a
            case UInt8(ascii: "a"):
                _ = try varint()
                var a: [Any] = []
                while pos < bytes.count && bytes[pos] != UInt8(ascii: "@") { _ = try value(); a.append(try value()) }
                pos += 1; _ = try varint(); _ = try varint()
                return a
            case UInt8(ascii: "-"): return NSNull()     // trou dans un tableau
            default: throw Bad.format
            }
        }
    }
}
