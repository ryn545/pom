import AppKit
import SwiftUI

/// Barre d'usage de Claude, en natif : limite de 5 h, semaine et contexte de la dernière session.
/// Lit les mêmes données que le mod aiblueprint (son cache des limites) et la dernière transcription.
final class UsageBar: NSObject, ObservableObject {
    struct Limit { var percent: Double; var resetsAt: Date? }
    struct Context { var tokens: Int; var window: Int; var project: String }

    @Published var session: Limit?
    @Published var week: Limit?
    @Published var context: Context?
    @Published var updated: Date?

    private var item: NSStatusItem!
    private let popover = NSPopover()
    private var timer: Timer?
    private let home = FileManager.default.homeDirectoryForCurrentUser

    func start() {
        item = NSStatusBar.system.statusItem(withLength: NSStatusItem.variableLength)
        item.button?.target = self
        item.button?.action = #selector(toggle(_:))
        popover.behavior = .transient
        popover.animates = true
        popover.contentViewController = NSHostingController(rootView: UsagePanel(bar: self))
        refresh()
        timer = Timer.scheduledTimer(withTimeInterval: 60, repeats: true) { [weak self] _ in self?.refresh() }
    }

    @objc private func toggle(_ sender: NSStatusBarButton) {
        if popover.isShown { popover.performClose(sender); return }
        refresh()
        popover.show(relativeTo: sender.bounds, of: sender, preferredEdge: .minY)
        popover.contentViewController?.view.window?.makeKey()
    }

    func refresh() {
        readLimits()
        readContext()
        updated = Date()
        drawButton()
    }

    // MARK: Données

    private func readLimits() {
        let url = home.appendingPathComponent(".claude/scripts/statusline/data/usage-limits-cache.json")
        guard let data = try? Data(contentsOf: url),
              let json = try? JSONSerialization.jsonObject(with: data) as? [String: Any],
              let d = json["data"] as? [String: Any] else { return }
        let iso = ISO8601DateFormatter()
        iso.formatOptions = [.withInternetDateTime, .withFractionalSeconds]
        func limit(_ key: String) -> Limit? {
            guard let w = d[key] as? [String: Any], let p = (w["utilization"] as? NSNumber)?.doubleValue else { return nil }
            let reset = (w["resets_at"] as? String).flatMap { iso.date(from: $0) ?? ISO8601DateFormatter().date(from: $0) }
            return Limit(percent: p, resetsAt: reset)
        }
        session = limit("five_hour")
        week = limit("seven_day")
    }

    /// Contexte de la session Claude Code la plus récente : jetons du dernier message de Claude.
    private func readContext() {
        let root = home.appendingPathComponent(".claude/projects")
        let fm = FileManager.default
        var newest: (URL, Date)?
        for dir in (try? fm.contentsOfDirectory(at: root, includingPropertiesForKeys: nil)) ?? [] {
            // Les discussions de Pom lui-même ne comptent pas.
            if dir.lastPathComponent.contains("compagnon-chat") { continue }
            for f in (try? fm.contentsOfDirectory(at: dir, includingPropertiesForKeys: [.contentModificationDateKey])) ?? []
            where f.pathExtension == "jsonl" {
                let at = (try? f.resourceValues(forKeys: [.contentModificationDateKey]))?.contentModificationDate ?? .distantPast
                if at > (newest?.1 ?? .distantPast) { newest = (f, at) }
            }
        }
        guard let (file, _) = newest, let h = try? FileHandle(forReadingFrom: file) else { context = nil; return }
        defer { try? h.close() }
        let size = (try? h.seekToEnd()) ?? 0
        try? h.seek(toOffset: size > 400_000 ? size - 400_000 : 0)
        guard let text = String(data: h.readDataToEndOfFile(), encoding: .utf8) else { return }
        for line in text.split(separator: "\n").reversed() where line.contains("\"usage\"") && line.contains("\"assistant\"") {
            guard let obj = try? JSONSerialization.jsonObject(with: Data(line.utf8)) as? [String: Any],
                  let msg = obj["message"] as? [String: Any], let u = msg["usage"] as? [String: Any] else { continue }
            let n = ["input_tokens", "cache_creation_input_tokens", "cache_read_input_tokens"]
                .compactMap { (u[$0] as? NSNumber)?.intValue }.reduce(0, +)
            guard n > 0 else { continue }
            let project = (obj["cwd"] as? String).map { URL(fileURLWithPath: $0).lastPathComponent } ?? ""
            context = Context(tokens: n, window: n > 200_000 ? 1_000_000 : 200_000, project: project)
            return
        }
    }

    // MARK: Bouton de la barre des menus

    private func drawButton() {
        guard let button = item?.button else { return }
        let p = session?.percent ?? week?.percent
        button.image = UsageBar.ring(p ?? 0)
        button.imagePosition = .imageLeading
        let font = NSFont.monospacedDigitSystemFont(ofSize: 12, weight: .semibold)
        button.attributedTitle = NSAttributedString(string: p.map { " \(Int($0.rounded())) %" } ?? "",
                                                    attributes: [.font: font])
        button.toolTip = "Utilisation de Claude"
    }

    /// Petit anneau de progression, dessiné en gabarit pour suivre le thème de la barre des menus.
    static func ring(_ percent: Double) -> NSImage {
        let s: CGFloat = 15
        let img = NSImage(size: NSSize(width: s, height: s), flipped: false) { r in
            let rect = r.insetBy(dx: 1.75, dy: 1.75)
            let track = NSBezierPath(ovalIn: rect)
            track.lineWidth = 2.5
            NSColor.black.withAlphaComponent(0.3).setStroke()
            track.stroke()
            let c = NSPoint(x: r.midX, y: r.midY)
            let arc = NSBezierPath()
            arc.appendArc(withCenter: c, radius: rect.width / 2, startAngle: 90,
                          endAngle: 90 - 360 * CGFloat(min(max(percent, 0), 100) / 100), clockwise: true)
            arc.lineWidth = 2.5
            arc.lineCapStyle = .round
            NSColor.black.setStroke()
            arc.stroke()
            return true
        }
        img.isTemplate = true
        return img
    }
}

// MARK: Panneau

private struct UsagePanel: View {
    @ObservedObject var bar: UsageBar

    var body: some View {
        VStack(alignment: .leading, spacing: 14) {
            HStack {
                Text("Utilisation de Claude").font(.system(size: 13, weight: .bold))
                Spacer()
                Button { bar.refresh() } label: {
                    Image(systemName: "arrow.clockwise").font(.system(size: 11, weight: .semibold))
                }
                .buttonStyle(.borderless)
                .help("Actualiser")
            }
            if let s = bar.session {
                row("Session", sub: "limite de 5 h", value: s.percent, reset: s.resetsAt, window: 5 * 3600)
            }
            if let w = bar.week {
                row("Semaine", sub: "limite de 7 jours", value: w.percent, reset: w.resetsAt, window: 7 * 86400)
            }
            if let c = bar.context {
                contextRow(c)
            }
            if bar.session == nil && bar.week == nil && bar.context == nil {
                Text("Pas encore de données. Ouvre une session Claude Code.")
                    .font(.system(size: 12)).foregroundStyle(.secondary)
            }
            if let u = bar.updated {
                Text("Mis à jour à \(u.formatted(date: .omitted, time: .shortened))")
                    .font(.system(size: 10.5)).foregroundStyle(.tertiary)
            }
        }
        .padding(16)
        .frame(width: 280)
    }

    private func row(_ title: String, sub: String, value: Double, reset: Date?, window: TimeInterval) -> some View {
        VStack(alignment: .leading, spacing: 6) {
            HStack(alignment: .firstTextBaseline) {
                Text(title).font(.system(size: 12.5, weight: .semibold))
                Text(sub).font(.system(size: 11)).foregroundStyle(.secondary)
                Spacer()
                Text("\(Int(value.rounded())) %").font(.system(size: 15, weight: .bold).monospacedDigit())
            }
            Gauge(value: value / 100, color: color(value))
            HStack {
                if let reset { Text("Réinitialisation dans \(left(reset))") }
                Spacer()
                if let reset, let pace = pace(value, reset: reset, window: window) {
                    Text(pace >= 0 ? "\(Int(pace.rounded())) % d'avance" : "\(Int((-pace).rounded())) % de retard")
                        .foregroundStyle(pace >= 0 ? Color.secondary : Color.orange)
                }
            }
            .font(.system(size: 10.5).monospacedDigit()).foregroundStyle(.secondary)
        }
    }

    private func contextRow(_ c: UsageBar.Context) -> some View {
        let p = Double(c.tokens) / Double(c.window) * 100
        return VStack(alignment: .leading, spacing: 6) {
            HStack(alignment: .firstTextBaseline) {
                Text("Contexte").font(.system(size: 12.5, weight: .semibold))
                Text(c.project).font(.system(size: 11)).foregroundStyle(.secondary).lineLimit(1)
                Spacer()
                Text("\(k(c.tokens)) / \(k(c.window))").font(.system(size: 13, weight: .bold).monospacedDigit())
            }
            Gauge(value: p / 100, color: .accentColor)
        }
    }

    /// Avance (positive) ou retard sur un rythme régulier : temps écoulé moins part utilisée.
    private func pace(_ used: Double, reset: Date, window: TimeInterval) -> Double? {
        let remaining = reset.timeIntervalSinceNow
        guard remaining > 0, remaining <= window else { return nil }
        return (window - remaining) / window * 100 - used
    }

    private func left(_ d: Date) -> String {
        let m = max(0, Int(d.timeIntervalSinceNow / 60))
        if m < 60 { return "\(m) min" }
        let h = m / 60
        return h < 24 ? "\(h) h \(String(format: "%02d", m % 60))" : "\(h / 24) j \(h % 24) h"
    }

    private func k(_ n: Int) -> String { n >= 1000 ? "\(Int((Double(n) / 1000).rounded())) k" : "\(n)" }

    private func color(_ p: Double) -> Color { p >= 80 ? .red : p >= 50 ? .orange : .green }
}

/// Jauge fine et arrondie, comme dans les réglages de macOS.
private struct Gauge: View {
    var value: Double
    var color: Color
    var body: some View {
        GeometryReader { g in
            ZStack(alignment: .leading) {
                Capsule().fill(Color.primary.opacity(0.1))
                Capsule().fill(color).frame(width: max(6, g.size.width * min(max(value, 0), 1)))
            }
        }
        .frame(height: 6)
        .animation(.easeOut(duration: 0.4), value: value)
    }
}
