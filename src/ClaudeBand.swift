import AppKit
import SwiftUI

/// Barre d'usage native, posée par-dessus la bande du mod aiblueprint au-dessus de la zone de saisie
/// de l'app Claude. Les chiffres sont lus dans cette bande par l'accessibilité, et les boutons Codex
/// et ⚙ y sont pressés : le mod reste la source, la barre Swift n'en change que l'apparence.
final class ClaudeBand: NSObject, ObservableObject {
    struct Limit: Equatable { var label: String; var percent: Double; var pace: String?; var reset: String? }
    @Published var contextText: String?
    @Published var contextPercent: Double?
    @Published var cost: String?
    @Published var limits: [Limit] = []
    @Published var codexOn = false

    private let bundleID = "com.anthropic.claudefordesktop"
    private var panel: NSPanel!
    private var timer: Timer?
    private var codexButton: AXUIElement?
    private var gearButton: AXUIElement?
    private var pid: pid_t = 0
    private var lastSearch = Date.distantPast

    func start() {
        let p = NSPanel(contentRect: .zero, styleMask: [.borderless, .nonactivatingPanel], backing: .buffered, defer: true)
        p.isOpaque = false
        p.backgroundColor = .clear
        p.hasShadow = false
        p.level = .floating
        p.hidesOnDeactivate = false
        p.collectionBehavior = [.canJoinAllSpaces, .fullScreenAuxiliary, .transient]
        p.contentView = NSHostingView(rootView: BandView(band: self))
        panel = p
        timer = Timer.scheduledTimer(withTimeInterval: 0.25, repeats: true) { [weak self] _ in self?.tick() }
    }

    // MARK: Suivi de la bande

    private func tick() {
        guard AXIsProcessTrusted(),
              let app = NSWorkspace.shared.frontmostApplication, app.bundleIdentifier == bundleID else { hide(); return }
        if app.processIdentifier != pid {
            pid = app.processIdentifier
            codexButton = nil
            let ax = AXUIElementCreateApplication(pid)
            AXUIElementSetAttributeValue(ax, "AXManualAccessibility" as CFString, kCFBooleanTrue)
        }
        // Le bouton Codex du mod sert de repère ; on le recherche s'il a disparu (nouvelle fenêtre, nouvelle vue).
        if codexButton == nil || frame(codexButton!) == nil {
            guard Date().timeIntervalSince(lastSearch) > 0.8 else { hide(); return }
            lastSearch = Date()
            codexButton = findCodex()
            guard codexButton != nil else { hide(); return }
        }
        guard let codex = codexButton, let row = parent(codex), let band = bandContainer(from: codex),
              let rect = frame(band), rect.width > 200 else { hide(); return }
        // Menu « / » ou « @ » ouvert au-dessus de la saisie : on s'efface pour ne pas le cacher.
        if menuOpen() { hide(); return }
        read(row)
        place(rect)
    }

    private func hide() { if panel?.isVisible == true { panel.orderOut(nil) } }

    /// Couvre la bande du mod (sa première rangée), en coordonnées de l'écran.
    private func place(_ r: CGRect) {
        guard let top = NSScreen.screens.first?.frame.maxY else { return }
        let f = NSRect(x: r.minX, y: top - r.maxY, width: r.width, height: r.height)
        if panel.frame != f { panel.setFrame(f, display: true) }
        if !panel.isVisible { panel.orderFrontRegardless() }
    }

    // MARK: Lecture

    private func read(_ row: AXUIElement) {
        var items: [(role: String, text: String)] = []
        func walk(_ e: AXUIElement, _ d: Int) {
            guard d < 12 else { return }
            let role = attr(e, kAXRoleAttribute) as? String ?? ""
            let text = [kAXTitleAttribute, kAXValueAttribute, kAXDescriptionAttribute]
                .compactMap { attr(e, $0) as? String }.first { !$0.isEmpty } ?? ""
            if !text.isEmpty, role == "AXStaticText" || role == "AXImage" || role == "AXButton" {
                items.append((role, text.trimmingCharacters(in: .whitespaces)))
                if role == "AXButton" {
                    if text.contains("Codex") { codexButton = e }
                    if text.contains("⚙") { gearButton = e }
                    return
                }
            }
            for c in attr(e, kAXChildrenAttribute) as? [AXUIElement] ?? [] { walk(c, d + 1) }
        }
        walk(row, 0)

        var ctx: String?, ctxP: Double?, cost: String?, limits: [Limit] = [], codex = false
        var current: Limit?
        func flush() { if let c = current { limits.append(c) }; current = nil }
        for (role, t) in items {
            if role == "AXButton" {
                if t.contains("Codex") { codex = t.contains("●") }
                continue
            }
            if role == "AXImage", t.hasPrefix("Contexte ") {
                let v = String(t.dropFirst("Contexte ".count))
                ctx = v
                let parts = v.split(separator: "/").map { tokens(String($0)) }
                if parts.count == 2, parts[1] > 0 { ctxP = parts[0] / parts[1] * 100 }
                continue
            }
            if role == "AXImage", let sp = t.lastIndex(of: " "), t.hasSuffix("%") {
                flush()
                current = Limit(label: String(t[..<sp]), percent: Double(t[t.index(after: sp)...].dropLast()) ?? 0)
                continue
            }
            if role == "AXStaticText" {
                if t.hasPrefix("$") { cost = t; continue }
                if current != nil {
                    if t.hasPrefix("+") || t.hasPrefix("-") { current?.pace = t }
                    else if let last = t.last, "mhj".contains(last), t.dropLast().allSatisfy(\.isNumber) { current?.reset = t }
                }
            }
        }
        flush()
        if contextText != ctx { contextText = ctx }
        if contextPercent != ctxP { contextPercent = ctxP }
        if self.cost != cost { self.cost = cost }
        if self.limits != limits { self.limits = limits }
        if codexOn != codex { codexOn = codex }
    }

    private func tokens(_ s: String) -> Double {
        let t = s.trimmingCharacters(in: .whitespaces).lowercased()
        if t.hasSuffix("m"), let v = Double(t.dropLast()) { return v * 1_000_000 }
        if t.hasSuffix("k"), let v = Double(t.dropLast()) { return v * 1000 }
        return Double(t) ?? 0
    }

    // MARK: Actions (pressées dans la bande du mod)

    func toggleCodex() { if let b = codexButton { AXUIElementPerformAction(b, kAXPressAction as CFString) } }
    func openSettings() { if let b = gearButton { AXUIElementPerformAction(b, kAXPressAction as CFString) } }

    // MARK: Accessibilité

    private func attr(_ e: AXUIElement, _ a: String) -> AnyObject? {
        var v: AnyObject?
        return AXUIElementCopyAttributeValue(e, a as CFString, &v) == .success ? v : nil
    }
    private func parent(_ e: AXUIElement) -> AXUIElement? {
        guard let p = attr(e, kAXParentAttribute), CFGetTypeID(p) == AXUIElementGetTypeID() else { return nil }
        return (p as! AXUIElement)
    }
    private func frame(_ e: AXUIElement) -> CGRect? {
        var p = CGPoint.zero, s = CGSize.zero
        guard let pv = attr(e, kAXPositionAttribute), let sv = attr(e, kAXSizeAttribute) else { return nil }
        AXValueGetValue(pv as! AXValue, .cgPoint, &p)
        AXValueGetValue(sv as! AXValue, .cgSize, &s)
        return s.width > 0 ? CGRect(origin: p, size: s) : nil
    }

    /// Le cadre de la bande : le premier parent du bouton nettement plus large et plus haut que sa rangée.
    private func bandContainer(from codex: AXUIElement) -> AXUIElement? {
        guard let row = parent(codex), let rf = frame(row) else { return nil }
        var e = row
        for _ in 0..<4 {
            guard let p = parent(e), let f = frame(p) else { break }
            if f.height >= rf.height + 10 && f.height < rf.height + 40 { return p }
            if f.height >= rf.height + 40 { break }
            e = p
        }
        return row
    }

    private func findCodex() -> AXUIElement? {
        let ax = AXUIElementCreateApplication(pid)
        guard let win = attr(ax, kAXFocusedWindowAttribute), CFGetTypeID(win) == AXUIElementGetTypeID() else { return nil }
        var n = 0
        func search(_ e: AXUIElement) -> AXUIElement? {
            n += 1
            if n > 5000 { return nil }
            if attr(e, kAXRoleAttribute) as? String == "AXButton", (attr(e, kAXTitleAttribute) as? String ?? "").contains("Codex") { return e }
            for c in attr(e, kAXChildrenAttribute) as? [AXUIElement] ?? [] { if let r = search(c) { return r } }
            return nil
        }
        return search(win as! AXUIElement)
    }

    /// Vrai quand la saisie commence par « / » ou « @ » : Claude affiche alors son menu au-dessus.
    private func menuOpen() -> Bool {
        let ax = AXUIElementCreateApplication(pid)
        guard let f = attr(ax, kAXFocusedUIElementAttribute), CFGetTypeID(f) == AXUIElementGetTypeID() else { return false }
        let el = f as! AXUIElement
        guard attr(el, kAXRoleAttribute) as? String == "AXTextArea", let v = attr(el, kAXValueAttribute) as? String else { return false }
        let t = v.trimmingCharacters(in: .whitespacesAndNewlines)
        return t.hasPrefix("/") || t.hasPrefix("@")
    }
}

// MARK: Vue

private struct BandView: View {
    @ObservedObject var band: ClaudeBand

    var body: some View {
        HStack(spacing: 0) {
            HStack(spacing: 11) {
                if let ctx = band.contextText {
                    segment("Contexte", percent: band.contextPercent ?? 0, color: .blue, value: pretty(ctx), extra: band.cost.map(euroStyle))
                }
                ForEach(band.limits, id: \.label) { l in
                    divider
                    limit(l)
                }
            }
            Spacer(minLength: 6)
            codex
            Button(action: band.openSettings) {
                Image(systemName: "gearshape").font(.system(size: 12, weight: .medium)).foregroundStyle(.secondary)
                    .frame(width: 26, height: 26).contentShape(Rectangle())
            }
            .buttonStyle(.plain)
            .help("Réglages de la barre")
        }
        .padding(.horizontal, 14)
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .background(.regularMaterial, in: RoundedRectangle(cornerRadius: 12, style: .continuous))
        .background(RoundedRectangle(cornerRadius: 12, style: .continuous).fill(Color(nsColor: .windowBackgroundColor)))
        .overlay(RoundedRectangle(cornerRadius: 12, style: .continuous).strokeBorder(Color.primary.opacity(0.08), lineWidth: 0.5))
        .environment(\.colorScheme, .dark)
    }

    private var divider: some View {
        Rectangle().fill(Color.primary.opacity(0.12)).frame(width: 0.5, height: 18)
    }

    private func segment(_ title: String, percent: Double, color: Color, value: String, extra: String?) -> some View {
        HStack(spacing: 6) {
            Text(title).font(.system(size: 11.5, weight: .medium)).foregroundStyle(.secondary)
            ThinGauge(value: percent / 100, color: color).frame(width: 38)
            Text(value).font(.system(size: 12.5, weight: .bold).monospacedDigit()).lineLimit(1).fixedSize()
            if let extra {
                Text(extra).font(.system(size: 12.5, weight: .semibold).monospacedDigit()).foregroundStyle(.secondary)
            }
        }
        .lineLimit(1).fixedSize()
    }

    private func limit(_ l: ClaudeBand.Limit) -> some View {
        let name = l.label == "5h" || l.label == "5H" ? "Session" : l.label == "Week" ? "Semaine" : l.label
        return HStack(spacing: 6) {
            Text(name).font(.system(size: 11.5, weight: .medium)).foregroundStyle(.secondary)
            ThinGauge(value: l.percent / 100, color: color(l.percent)).frame(width: 38)
            Text("\(Int(l.percent.rounded())) %").font(.system(size: 12.5, weight: .bold).monospacedDigit())
            if let pace = l.pace {
                Text(pace.replacingOccurrences(of: ".", with: ",").replacingOccurrences(of: "%", with: " %"))
                    .font(.system(size: 11, weight: .semibold).monospacedDigit())
                    .foregroundStyle(pace.hasPrefix("-") ? Color.orange : Color.green)
            }
            if let reset = l.reset {
                HStack(spacing: 3) {
                    Image(systemName: "arrow.clockwise").font(.system(size: 8.5, weight: .semibold))
                    Text(reset.replacingOccurrences(of: "h", with: " h").replacingOccurrences(of: "j", with: " j").replacingOccurrences(of: "m", with: " min"))
                }
                .font(.system(size: 11).monospacedDigit()).foregroundStyle(.tertiary)
            }
        }
        .lineLimit(1).fixedSize()
        .help(name == "Session" ? "Limite de 5 h" : name == "Semaine" ? "Limite de 7 jours" : name)
    }

    private var codex: some View {
        Button(action: band.toggleCodex) {
            HStack(spacing: 6) {
                Circle().fill(band.codexOn ? Color.green : Color.primary.opacity(0.3)).frame(width: 6, height: 6)
                Text("Codex").font(.system(size: 11.5, weight: .semibold))
                    .foregroundStyle(band.codexOn ? Color.primary : Color.secondary)
            }
            .padding(.horizontal, 10).frame(height: 24)
            .background(Capsule().fill(Color.primary.opacity(band.codexOn ? 0.14 : 0.07)))
            .contentShape(Capsule())
            .fixedSize()
        }
        .buttonStyle(.plain)
        .help(band.codexOn ? "Désactiver Codex" : "Activer Codex")
    }

    private func pretty(_ ctx: String) -> String { ctx.replacingOccurrences(of: "/", with: " / ").replacingOccurrences(of: "k", with: " k") }
    /// « $16.6 » → « 16,6 $ ».
    private func euroStyle(_ c: String) -> String { c.dropFirst().replacingOccurrences(of: ".", with: ",") + " $" }
    private func color(_ p: Double) -> Color { p >= 90 ? .red : p >= 75 ? .orange : p >= 50 ? .yellow : .green }
}

/// Jauge fine et arrondie.
private struct ThinGauge: View {
    var value: Double
    var color: Color
    var body: some View {
        GeometryReader { g in
            ZStack(alignment: .leading) {
                Capsule().fill(Color.primary.opacity(0.14))
                Capsule().fill(color).frame(width: max(4, g.size.width * min(max(value, 0), 1)))
            }
        }
        .frame(height: 4)
        .animation(.easeOut(duration: 0.4), value: value)
    }
}
