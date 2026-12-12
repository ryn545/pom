import Cocoa
import SwiftUI

// Le mini Pom : quand on sélectionne du texte dans une autre app, un petit Pom apparaît près
// de la souris. Un clic ouvre une consigne et trois boutons : Corriger, Reformuler, Expliquer.
// Il faut autoriser CompClaude dans Réglages Système › Confidentialité et sécurité › Accessibilité.

enum SelectionAction { case fix, rephrase, explain }

@MainActor final class SelectionModel: ObservableObject {
    @Published var expanded = false
    @Published var instruction = ""
    @Published var busy: String?
    var onExpand: (() -> Void)?
    var onAction: ((SelectionAction) -> Void)?
    var onClose: (() -> Void)?
}

struct SelectionView: View {
    @ObservedObject var model: SelectionModel
    @ObservedObject var mood: Mood

    var body: some View {
        Group { if model.expanded { card } else { mini } }
            .padding(10)   // place pour l'ombre
    }

    private func pom(_ size: CGFloat) -> some View {
        CharacterView(mood: mood, zFloat: false)
            .scaleEffect(size / 110)
            .frame(width: size, height: size)
    }

    private var mini: some View {
        Button { model.onExpand?() } label: {
            pom(34)
                .frame(width: 44, height: 44)
                .background(.regularMaterial, in: Circle())
                .overlay(Circle().strokeBorder(Color.white.opacity(0.5), lineWidth: 0.5))
                .shadow(color: .black.opacity(0.18), radius: 6, y: 2)
        }
        .buttonStyle(HoverGlow())
        .help("Demander à Pom")
    }

    private var card: some View {
        VStack(alignment: .leading, spacing: 9) {
            HStack(spacing: 8) {
                pom(26)
                TextField("Une consigne ? (facultatif)", text: $model.instruction)
                    .textFieldStyle(.plain)
                    .font(.system(size: 13, design: .rounded))
                    .disabled(model.busy != nil)
                    // Entrée envoie la consigne à Pom avec le passage (comme « Expliquer »).
                    .onSubmit { if model.busy == nil { model.onAction?(.explain) } }
                Button { model.onClose?() } label: {
                    Image(systemName: "xmark").font(.system(size: 10, weight: .bold)).foregroundStyle(.secondary)
                        .frame(width: 20, height: 20)
                }
                .buttonStyle(HoverGlow()).help("Fermer")
            }
            if let busy = model.busy {
                HStack(spacing: 7) {
                    ProgressView().controlSize(.small)
                    Text(busy).font(.system(size: 12.5, weight: .medium, design: .rounded)).foregroundStyle(.secondary)
                }
                .frame(maxWidth: .infinity, minHeight: 28)
            } else {
                HStack(spacing: 6) {
                    action("Corriger", "checkmark", .fix)
                    action("Reformuler", "arrow.triangle.2.circlepath", .rephrase)
                    action("Expliquer", "bubble.left", .explain)
                }
            }
        }
        .padding(12)
        .frame(width: 300)
        .background(.regularMaterial, in: RoundedRectangle(cornerRadius: 16, style: .continuous))
        .overlay(RoundedRectangle(cornerRadius: 16, style: .continuous).strokeBorder(Color.white.opacity(0.5), lineWidth: 0.5))
        .shadow(color: .black.opacity(0.16), radius: 10, y: 4)
        .onExitCommand { model.onClose?() }
    }

    private func action(_ title: String, _ icon: String, _ a: SelectionAction) -> some View {
        Button { model.onAction?(a) } label: {
            Label(title, systemImage: icon)
                .font(.system(size: 12, weight: .semibold, design: .rounded))
                .frame(maxWidth: .infinity, minHeight: 28)
                .background(Color.primary.opacity(0.07), in: Capsule())
        }
        .buttonStyle(HoverGlow())
    }
}

final class SelectionPanel: NSPanel {
    override var canBecomeKey: Bool { true }
    override var canBecomeMain: Bool { false }
}

@MainActor final class SelectionHelper {
    unowned let app: AppDelegate
    let model = SelectionModel()
    let panel: SelectionPanel
    let host: NSHostingView<SelectionView>
    /// Un Claude à part, sans mémoire, qui ne renvoie que le texte retouché.
    let editChat = PomChat()

    // La sélection en cours.
    var element: AXUIElement?       // nil : lue par copier (Cmd+C), sans accès direct
    var text = ""
    var pid: pid_t = 0
    var downAt = NSPoint.zero
    var monitors: [Any] = []

    init(app: AppDelegate) {
        self.app = app
        editChat.system = "Tu retouches des textes. Tu renvoies uniquement le texte demandé, sans guillemets, sans commentaire et sans mise en forme Markdown ajoutée."
        host = FirstMouseHost(rootView: SelectionView(model: model, mood: app.mood))
        panel = SelectionPanel(contentRect: NSRect(x: 0, y: 0, width: 64, height: 64),
                               styleMask: [.borderless, .nonactivatingPanel], backing: .buffered, defer: true)
        panel.isOpaque = false
        panel.backgroundColor = .clear
        panel.hasShadow = false
        panel.level = .popUpMenu
        panel.collectionBehavior = [.canJoinAllSpaces, .fullScreenAuxiliary, .ignoresCycle]
        panel.hidesOnDeactivate = false
        panel.contentView = host
        // Si le contenu fait grandir la fenêtre, on la garde entière dans l'écran.
        NotificationCenter.default.addObserver(forName: NSWindow.didResizeNotification, object: panel, queue: .main) { [weak self] _ in
            MainActor.assumeIsolated {
                guard let self, self.panel.isVisible else { return }
                self.fitOnScreen(keepTop: self.panel.frame.maxY, left: self.panel.frame.minX)
            }
        }
        model.onExpand = { [weak self] in self?.expand() }
        model.onClose = { [weak self] in self?.hide() }
        model.onAction = { [weak self] in self?.run($0) }

        // Demander l'accès une seule fois ; sans lui, le mini Pom reste simplement absent.
        let asked = UserDefaults.standard.bool(forKey: "axSelectionAsked")
        _ = AXIsProcessTrustedWithOptions(["AXTrustedCheckOptionPrompt": !asked] as CFDictionary)
        UserDefaults.standard.set(true, forKey: "axSelectionAsked")
        if CommandLine.arguments.contains("--demo-selection") {   // aperçu pour vérifier le rendu
            text = "Ceci est un test"
            DispatchQueue.main.asyncAfter(deadline: .now() + 1) { [weak self] in
                self?.show(at: NSPoint(x: 1000, y: 400))
                DispatchQueue.main.asyncAfter(deadline: .now() + 1.5) { self?.expand() }
            }
        }
        if let m = NSEvent.addGlobalMonitorForEvents(matching: .leftMouseDown, handler: { [weak self] _ in self?.mouseDown() }) { monitors.append(m) }
        if let m = NSEvent.addGlobalMonitorForEvents(matching: .leftMouseUp, handler: { [weak self] e in self?.mouseUp(e) }) { monitors.append(m) }
        if let m = NSEvent.addGlobalMonitorForEvents(matching: .keyDown, handler: { [weak self] e in self?.keyDown(e) }) { monitors.append(m) }
    }

    // MARK: Souris

    func mouseDown() {
        downAt = NSEvent.mouseLocation
        if panel.isVisible, model.busy == nil { hide() }
    }

    var keyTimer: DispatchWorkItem?

    /// Sélection au clavier : Maj + flèches (avec ⌥ ou ⌘), Maj + début/fin/page, ou ⌘A.
    func keyDown(_ e: NSEvent) {
        let f = e.modifierFlags.intersection(.deviceIndependentFlagsMask)
        let moveKeys: Set<UInt16> = [123, 124, 125, 126, 115, 119, 116, 121]
        let selecting = (f.contains(.shift) && moveKeys.contains(e.keyCode))
            || (f.contains(.command) && !f.contains(.shift) && e.charactersIgnoringModifiers?.lowercased() == "a")
        keyTimer?.cancel()
        guard selecting else {
            if panel.isVisible, model.busy == nil, !model.expanded { hide() }   // on tape : il s'efface
            return
        }
        if panel.isVisible, !model.expanded, model.busy == nil { hide() }
        // Attendre la fin de la sélection (touches répétées) avant de la lire.
        let work = DispatchWorkItem { [weak self] in self?.keySelectionDone() }
        keyTimer = work
        DispatchQueue.main.asyncAfter(deadline: .now() + 0.35, execute: work)
    }

    func keySelectionDone() {
        guard model.busy == nil, !model.expanded, AXIsProcessTrusted(),
              let front = NSWorkspace.shared.frontmostApplication,
              front.processIdentifier != ProcessInfo.processInfo.processIdentifier,
              !Self.ignored.contains(front.bundleIdentifier ?? "") else { return }
        // Attendre que Maj/⌘/⌥ soient relâchées : sinon la copie de secours deviendrait ⌘⇧C.
        if !NSEvent.modifierFlags.intersection([.shift, .command, .option, .control]).isEmpty {
            let work = DispatchWorkItem { [weak self] in self?.keySelectionDone() }
            keyTimer = work
            DispatchQueue.main.asyncAfter(deadline: .now() + 0.15, execute: work)
            return
        }
        let pid = front.processIdentifier
        // Pages, Word… ne donnent pas le texte sélectionné : readSelection passe alors par une copie.
        readSelection(pid: pid) { [weak self] el, text in
            guard let self, let text, !text.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty,
                  NSWorkspace.shared.frontmostApplication?.processIdentifier == pid else { return }
            self.element = el; self.text = text; self.pid = pid
            let at = self.selectionPoint(el ?? self.focused(pid: pid)) ?? self.caretPoint(pid: pid) ?? NSEvent.mouseLocation
            self.show(at: at)
        }
    }

    /// Repli : coin haut droit de l'élément qui a le focus.
    func caretPoint(pid: pid_t) -> NSPoint? {
        guard let el = focused(pid: pid), let primary = NSScreen.screens.first else { return nil }
        var pv: CFTypeRef?, sv: CFTypeRef?
        guard AXUIElementCopyAttributeValue(el, kAXPositionAttribute as CFString, &pv) == .success,
              AXUIElementCopyAttributeValue(el, kAXSizeAttribute as CFString, &sv) == .success,
              let pv, let sv else { return nil }
        var pos = CGPoint.zero, size = CGSize.zero
        AXValueGetValue(pv as! AXValue, .cgPoint, &pos); AXValueGetValue(sv as! AXValue, .cgSize, &size)
        guard size.width > 0, size.width < 3000 else { return nil }
        return NSPoint(x: pos.x + size.width / 2, y: primary.frame.height - pos.y - min(size.height, 400) / 2)
    }

    /// Milieu du haut de la sélection, en coordonnées de l'écran (origine en bas à gauche).
    func selectionPoint(_ el: AXUIElement?) -> NSPoint? {
        guard let el else { return nil }
        var r: CFTypeRef?, b: CFTypeRef?
        guard AXUIElementCopyAttributeValue(el, kAXSelectedTextRangeAttribute as CFString, &r) == .success, let r,
              AXUIElementCopyParameterizedAttributeValue(el, kAXBoundsForRangeParameterizedAttribute as CFString, r, &b) == .success,
              let b, CFGetTypeID(b) == AXValueGetTypeID() else { return nil }
        var rect = CGRect.zero
        guard AXValueGetValue(b as! AXValue, .cgRect, &rect), rect.width > 0 || rect.height > 0,
              let primary = NSScreen.screens.first else { return nil }
        return NSPoint(x: rect.midX, y: primary.frame.height - rect.minY)
    }

    /// Apps où un double-clic ouvre au lieu de sélectionner (le Finder copierait le nom du fichier).
    static let ignored: Set<String> = ["com.apple.finder", "com.apple.dock"]

    func mouseUp(_ e: NSEvent) {
        let p = NSEvent.mouseLocation
        let dragged = hypot(p.x - downAt.x, p.y - downAt.y) > 4
        // Seulement après un glisser ou un double/triple clic : un simple clic ne sélectionne rien.
        guard dragged || e.clickCount >= 2, model.busy == nil, AXIsProcessTrusted(),
              let front = NSWorkspace.shared.frontmostApplication,
              front.processIdentifier != ProcessInfo.processInfo.processIdentifier,
              !Self.ignored.contains(front.bundleIdentifier ?? "") else { return }
        let pid = front.processIdentifier
        // Un double-clic peut ouvrir un fichier : attendre un peu et vérifier qu'on est toujours dans la même app.
        DispatchQueue.main.asyncAfter(deadline: .now() + (dragged ? 0.08 : 0.3)) { [weak self] in
            guard NSWorkspace.shared.frontmostApplication?.processIdentifier == pid else { return }
            self?.readSelection(pid: pid) { el, text in
                guard let self, let text, !text.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty,
                      NSWorkspace.shared.frontmostApplication?.processIdentifier == pid else { return }
                self.element = el; self.text = text; self.pid = pid
                // Toujours au-dessus de la sélection, au milieu : bornes données par l'app, sinon le haut du glisser.
                let top = max(self.downAt.y, p.y) + 20
                let fallback = NSPoint(x: dragged ? (self.downAt.x + p.x) / 2 : p.x, y: top)
                self.show(at: self.selectionPoint(el ?? self.focused(pid: pid)) ?? fallback)
            }
        }
    }

    // MARK: Lire et remplacer

    func focused(pid: pid_t) -> AXUIElement? {
        let appEl = AXUIElementCreateApplication(pid)
        // Chrome et les apps Electron n'exposent leur texte qu'une fois ce réglage posé.
        AXUIElementSetAttributeValue(appEl, "AXManualAccessibility" as CFString, kCFBooleanTrue)
        var f: CFTypeRef?
        guard AXUIElementCopyAttributeValue(appEl, kAXFocusedUIElementAttribute as CFString, &f) == .success, let f
        else { return nil }
        return (f as! AXUIElement)
    }

    func string(_ el: AXUIElement, _ attr: String) -> String? {
        var v: CFTypeRef?
        guard AXUIElementCopyAttributeValue(el, attr as CFString, &v) == .success else { return nil }
        return v as? String
    }

    func readSelection(pid: pid_t, done: @escaping (AXUIElement?, String?) -> Void) {
        if let el = focused(pid: pid), let s = string(el, kAXSelectedTextAttribute) {
            done(el, s); return
        }
        // Word, certaines pages… : pas d'accès direct, on passe par une copie puis on rend le presse-papiers.
        copySelection { done(nil, $0) }
    }

    func savePasteboard() -> [NSPasteboardItem] {
        (NSPasteboard.general.pasteboardItems ?? []).map { item in
            let copy = NSPasteboardItem()
            for t in item.types { if let d = item.data(forType: t) { copy.setData(d, forType: t) } }
            return copy
        }
    }

    func restorePasteboard(_ items: [NSPasteboardItem]) {
        let pb = NSPasteboard.general
        pb.clearContents()
        if !items.isEmpty { pb.writeObjects(items) }
    }

    /// Touche avec Cmd (8 = C, 9 = V : même place en AZERTY et en QWERTY).
    func pressCmd(_ key: CGKeyCode) {
        let src = CGEventSource(stateID: .hidSystemState)
        for down in [true, false] {
            let e = CGEvent(keyboardEventSource: src, virtualKey: key, keyDown: down)
            e?.flags = .maskCommand
            e?.post(tap: .cghidEventTap)
        }
    }

    func copySelection(done: @escaping (String?) -> Void) {
        let pb = NSPasteboard.general
        let saved = savePasteboard()
        let count = pb.changeCount
        pressCmd(8)
        DispatchQueue.main.asyncAfter(deadline: .now() + 0.18) { [weak self] in
            guard pb.changeCount != count else { done(nil); return }
            let s = pb.string(forType: .string)
            self?.restorePasteboard(saved)
            done(s)
        }
    }

    /// Remplace la sélection. Renvoie false si le texte n'est pas modifiable (la réponse ira alors dans le chat).
    func replace(with result: String) -> Bool {
        if let el = element {
            var settable: DarwinBoolean = false
            AXUIElementIsAttributeSettable(el, kAXSelectedTextAttribute as CFString, &settable)
            // La sélection a changé entre-temps : ne rien écraser au mauvais endroit.
            guard settable.boolValue, string(el, kAXSelectedTextAttribute) == text else { return false }
            let before = string(el, kAXValueAttribute)
            if AXUIElementSetAttributeValue(el, kAXSelectedTextAttribute as CFString, result as CFString) == .success,
               before == nil || string(el, kAXValueAttribute) != before {
                return true
            }
        }
        paste(result)
        return element != nil   // lue par copie : on colle, et la réponse reste aussi dans le chat
    }

    func paste(_ result: String) {
        let saved = savePasteboard()
        let pb = NSPasteboard.general
        pb.clearContents()
        pb.setString(result, forType: .string)
        NSRunningApplication(processIdentifier: pid)?.activate()
        DispatchQueue.main.asyncAfter(deadline: .now() + 0.15) { [weak self] in
            self?.pressCmd(9)
            DispatchQueue.main.asyncAfter(deadline: .now() + 0.5) { self?.restorePasteboard(saved) }
        }
    }

    // MARK: Panneau

    func show(at p: NSPoint) {
        model.expanded = false
        model.instruction = ""
        model.busy = nil
        let size = host.fittingSize
        var origin = NSPoint(x: p.x - size.width / 2, y: p.y + 6)   // centrée au-dessus de la sélection
        if let v = NSScreen.screens.first(where: { NSMouseInRect(p, $0.frame, false) })?.visibleFrame.insetBy(dx: 8, dy: 8) {
            origin.x = min(max(origin.x, v.minX), v.maxX - size.width)
            origin.y = min(max(origin.y, v.minY), v.maxY - size.height)
        }
        panel.setFrame(NSRect(origin: origin, size: size), display: true)
        panel.alphaValue = 0
        panel.orderFrontRegardless()
        NSAnimationContext.runAnimationGroup { $0.duration = 0.18; panel.animator().alphaValue = 1 }
    }

    func expand() {
        model.expanded = true
        host.layoutSubtreeIfNeeded()
        fitOnScreen(keepTop: panel.frame.maxY, left: panel.frame.minX)
        panel.makeKeyAndOrderFront(nil)
        // SwiftUI peut finir sa mise en page un instant plus tard : on remesure et on recale.
        DispatchQueue.main.async { [weak self] in
            guard let self, self.panel.isVisible else { return }
            self.host.layoutSubtreeIfNeeded()
            self.fitOnScreen(keepTop: self.panel.frame.maxY, left: self.panel.frame.minX)
        }
    }

    /// Taille réelle du contenu, puis cadre recalé pour rester entier dans l'écran (marge de 8 pt).
    func fitOnScreen(keepTop top: CGFloat, left: CGFloat) {
        let size = host.fittingSize
        var frame = NSRect(x: left, y: top - size.height, width: size.width, height: size.height)
        let screen = NSScreen.screens.first(where: { $0.frame.intersects(panel.frame) }) ?? panel.screen ?? NSScreen.main
        if let v = screen?.visibleFrame.insetBy(dx: 8, dy: 8) {
            frame.origin.x = min(max(frame.minX, v.minX), v.maxX - size.width)
            frame.origin.y = min(max(frame.minY, v.minY), v.maxY - size.height)
        }
        if frame != panel.frame { panel.setFrame(frame, display: true, animate: false) }
    }

    func hide() {
        model.busy = nil
        panel.orderOut(nil)
    }

    // MARK: Actions

    func run(_ action: SelectionAction) {
        let consigne = model.instruction.trimmingCharacters(in: .whitespacesAndNewlines)
        if action == .explain {
            hide()
            if !app.panel.isVisible { app.panel.orderFrontRegardless(); app.toggleItem?.title = "Masquer" }
            app.askPom(consigne.isEmpty ? "Explique-moi ce passage :\n\n« \(text) »" : "\(consigne)\n\n« \(text) »")
            return
        }
        let fix = action == .fix
        let task = fix
            ? "Corrige les fautes (orthographe, grammaire, accords, ponctuation) du texte ci-dessous, sans changer son sens, son ton ni sa langue."
            : "Reformule le texte ci-dessous pour le rendre plus clair et plus fluide, dans la même langue."
        let prompt = task + (consigne.isEmpty ? "" : "\nConsigne : \(consigne)")
            + "\nRéponds uniquement avec le nouveau texte.\n\n<texte>\n\(text)\n</texte>"
        model.busy = fix ? "Je corrige…" : "Je reformule…"
        app.mood.face = .working
        editChat.reset()
        editChat.ask(prompt) { [weak self] answer, ok in
            guard let self else { return }
            self.hide()
            self.app.mood.face = ok ? .happy : .normal
            self.app.setFace(.normal, after: 1.5)
            let result = self.clean(answer)
            if ok, self.replace(with: result) { return }
            self.showInChat(title: fix ? "Texte corrigé" : "Texte reformulé", detail: result)
        }
    }

    /// Enlève ce que le modèle ajoute parfois autour du texte (balises, guillemets).
    func clean(_ s: String) -> String {
        var r = s.trimmingCharacters(in: .whitespacesAndNewlines)
        r = r.replacingOccurrences(of: "<texte>", with: "").replacingOccurrences(of: "</texte>", with: "")
            .trimmingCharacters(in: .whitespacesAndNewlines)
        for (a, b) in [("«", "»"), ("\"", "\""), ("“", "”")] where r.hasPrefix(a) && r.hasSuffix(b) && !text.hasPrefix(a) {
            r = String(r.dropFirst(a.count).dropLast(b.count)).trimmingCharacters(in: .whitespacesAndNewlines)
        }
        // Garder les espaces de début et de fin de la sélection d'origine.
        let lead = String(text.prefix { $0.isWhitespace }), trail = String(text.reversed().prefix { $0.isWhitespace }.reversed())
        return lead + r + trail
    }

    func showInChat(title: String, detail: String) {
        if !app.panel.isVisible { app.panel.orderFrontRegardless(); app.toggleItem?.title = "Masquer" }
        app.cardDismissed = nil
        app.cardCodeSession = nil
        app.chatCard = Card(title: title, detail: detail, done: true, target: .chat, local: true)
        app.chatCardAt = Date()
        app.refreshCard()
    }
}

