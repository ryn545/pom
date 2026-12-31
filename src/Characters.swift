import SwiftUI
import AppKit

// MARK: - Liste des personnages

enum Skin: String, CaseIterable {
    case classic, football, cat, wizard, onigiri, cactus, astronaut, basket, elements

    var name: String {
        switch self {
        case .classic: return "Classique"
        case .football: return "Football"
        case .cat: return "Chat"
        case .wizard: return "Magicien"
        case .onigiri: return "Onigiri"
        case .cactus: return "Cactus"
        case .astronaut: return "Astronaute"
        case .basket: return "Basket"
        case .elements: return "Les 4 éléments"
        }
    }

    /// Zone du personnage à l'écran, agrandie selon la taille choisie, centrée sur Layout.bodyCenter.
    var hit: CGSize { CGSize(width: baseHit.width * Layout.pomScale, height: baseHit.height * Layout.pomScale) }
    /// Ce qui dépasse au-dessus, à l'écran.
    var topExtra: CGFloat { baseTopExtra * Layout.pomScale }

    /// Zone du personnage à sa taille normale (celle du dessin).
    var baseHit: CGSize {
        if self == .classic { return CGSize(width: 80, height: 74) }
        let u = Serie.unit(self)
        return CGSize(width: (self == .elements ? 220 : 100) * u, height: (Serie.ground(self) - Serie.top(self)) * u)
    }

    /// Style proposé au départ (on peut le changer dans le menu).
    var defaultLook: Look {
        switch self {
        case .astronaut, .basket, .elements: return .pixel
        default: return .round
        }
    }

    /// Ce qui dépasse au-dessus de la zone (oreilles, chapeau…), à la taille normale.
    var baseTopExtra: CGFloat {
        self == .classic ? 0 : Serie.rise(self) * Serie.unit(self)
    }

    /// Petit nom et caractère.
    var nickname: String {
        switch self {
        case .classic: return "Pom"
        case .football: return "Sifflet"
        case .cat: return "Miche"
        case .wizard: return "Grimoire"
        case .onigiri: return "Ume"
        case .cactus: return "Hourra"
        case .astronaut: return "Hublot"
        case .basket: return "Filet"
        case .elements: return "Allumette, Glaçon, Gland & Pissenlit"
        }
    }

    var trait: String {
        switch self {
        case .classic: return "calme et serviable"
        case .football: return "arbitre juste, carton toujours prêt"
        case .cat: return "pelote, sieste et petites moues"
        case .wizard: return "un livre de sorts qui scintille"
        case .onigiri: return "sautille dès qu'il est content"
        case .cactus: return "applaudit tout, piques comprises"
        case .astronaut: return "une planète en orbite autour du casque"
        case .basket: return "le panier qui ne rate jamais"
        case .elements: return "feu, eau, terre et air, en bande"
        }
    }

    /// Ce qu'il dit quand on le choisit.
    var hello: String {
        switch self {
        case .classic: return "Salut, moi c'est Pom !"
        case .football: return "Sifflet ! Coup d'envoi quand tu veux."
        case .cat: return "Miche. Je veux bien aider… entre deux siestes."
        case .wizard: return "Grimoire. Ouvre-moi, j'ai des sorts pour ton code."
        case .onigiri: return "Ume ! Prêt à sautiller avec toi."
        case .cactus: return "Hourra ! On applaudit chaque petite victoire."
        case .astronaut: return "Hublot au rapport, orbite stable !"
        case .basket: return "Filet ! Lance, je rattrape."
        case .elements: return "Allumette, Glaçon, Gland et Pissenlit, au complet !"
        }
    }

    /// Quand Claude Code a fini (tiré au hasard).
    var doneLines: [String] {
        switch self {
        case .classic: return ["C'est fini !", "Et voilà !"]
        case .football: return ["Coup de sifflet final !", "But validé !", "Fin du match !"]
        case .cat: return ["Fini. Sieste méritée.", "Miaou, c'est prêt."]
        case .wizard: return ["Abracadabra !", "Le sort a marché ✦"]
        case .onigiri: return ["C'est prêt, tout chaud !", "Hop, terminé !"]
        case .cactus: return ["Hourra !", "Bravo, bravo !"]
        case .astronaut: return ["Mission accomplie !", "Retour en orbite !"]
        case .basket: return ["Swish !", "Dans le filet !", "Panier !"]
        case .elements: return ["Les quatre ont fini !", "Équipe au complet !"]
        }
    }

    /// Quand on le réveille.
    var wakeLine: String {
        switch self {
        case .classic: return "Oh, coucou !"
        case .football: return "Reprise du jeu !"
        case .cat: return "Mrrr… quoi ?"
        case .wizard: return "Qui tourne mes pages ?"
        case .onigiri: return "Hop, debout !"
        case .cactus: return "Hourra, tu es là !"
        case .astronaut: return "Houston, je suis là !"
        case .basket: return "Prêt pour le prochain tir !"
        case .elements: return "Debout tout le monde !"
        }
    }
}

// MARK: - Style de dessin

enum Look: String, CaseIterable {
    case round, pixel
    var name: String { self == .round ? "Rond doux" : "Pixel" }
}

// MARK: - Couleurs du Mac

enum MacColor: String, CaseIterable {
    case silver, spaceGray, midnight, starlight, skyBlue, rose

    var name: String {
        switch self {
        case .silver: return "Argent"
        case .spaceGray: return "Gris sidéral"
        case .midnight: return "Minuit"
        case .starlight: return "Lumière stellaire"
        case .skyBlue: return "Bleu ciel"
        case .rose: return "Rose"
        }
    }

    /// Haut et bas du dégradé de l'écran, puis la base.
    var tones: (Color, Color, Color) {
        switch self {
        case .silver: return (Color(white: 0.80), Color(white: 0.66), Color(white: 0.57))
        case .spaceGray: return (Color(white: 0.48), Color(white: 0.36), Color(white: 0.30))
        case .midnight: return (Color(red: 0.24, green: 0.27, blue: 0.35), Color(red: 0.16, green: 0.18, blue: 0.24),
                                Color(red: 0.13, green: 0.15, blue: 0.2))
        case .starlight: return (Color(red: 0.93, green: 0.89, blue: 0.82), Color(red: 0.84, green: 0.79, blue: 0.7),
                                 Color(red: 0.76, green: 0.71, blue: 0.62))
        case .skyBlue: return (Color(red: 0.72, green: 0.82, blue: 0.9), Color(red: 0.58, green: 0.7, blue: 0.8),
                               Color(red: 0.5, green: 0.62, blue: 0.72))
        case .rose: return (Color(red: 0.94, green: 0.8, blue: 0.8), Color(red: 0.86, green: 0.68, blue: 0.69),
                            Color(red: 0.78, green: 0.6, blue: 0.61))
        }
    }

    var nsColor: NSColor {
        let (_, mid, _) = tones
        return NSColor(mid)
    }
}

/// Couleur du corps de Pom.
enum PomColor: String, CaseIterable {
    case cloud, claude, sky, mint, lavender, peach

    var name: String {
        switch self {
        case .cloud: return "Blanc nuage"
        case .claude: return "Orange Claude"
        case .sky: return "Bleu ciel"
        case .mint: return "Menthe"
        case .lavender: return "Lavande"
        case .peach: return "Pêche"
        }
    }

    private static func c(_ r: Double, _ g: Double, _ b: Double) -> Color { Color(red: r, green: g, blue: b) }

    /// Haut du dégradé, bas du dégradé (aussi bras et jambes), contour pixel, pieds pixel.
    var tones: (light: Color, shade: Color, edge: Color, feet: Color) {
        let c = PomColor.c
        switch self {
        case .cloud: return (c(0.99, 0.99, 1), c(0.86, 0.88, 0.93), c(0.77, 0.80, 0.86), c(0.72, 0.75, 0.81))
        case .claude: return (c(0.91, 0.56, 0.44), c(0.80, 0.42, 0.30), c(0.68, 0.34, 0.23), c(0.62, 0.30, 0.20))
        case .sky: return (c(0.80, 0.89, 0.98), c(0.60, 0.74, 0.90), c(0.50, 0.64, 0.82), c(0.45, 0.58, 0.76))
        case .mint: return (c(0.82, 0.95, 0.88), c(0.60, 0.82, 0.70), c(0.47, 0.70, 0.58), c(0.42, 0.64, 0.52))
        case .lavender: return (c(0.90, 0.87, 0.99), c(0.74, 0.69, 0.92), c(0.62, 0.56, 0.82), c(0.56, 0.50, 0.76))
        case .peach: return (c(1.0, 0.89, 0.82), c(0.96, 0.74, 0.62), c(0.86, 0.62, 0.50), c(0.80, 0.56, 0.45))
        }
    }

    var nsColor: NSColor { NSColor(tones.shade) }
}

// MARK: - Formes

struct Triangle: Shape {
    func path(in r: CGRect) -> Path {
        var p = Path()
        p.move(to: CGPoint(x: r.midX, y: r.minY))
        p.addLine(to: CGPoint(x: r.maxX, y: r.maxY))
        p.addLine(to: CGPoint(x: r.minX, y: r.maxY))
        p.closeSubpath()
        return p
    }
}

/// Goutte, pointe en haut.
struct Drop: Shape {
    func path(in r: CGRect) -> Path {
        let rad = r.width / 2
        let cy = r.maxY - rad
        var p = Path()
        p.move(to: CGPoint(x: r.midX, y: r.minY))
        p.addQuadCurve(to: CGPoint(x: r.maxX, y: cy), control: CGPoint(x: r.maxX, y: r.minY + r.height * 0.42))
        p.addArc(center: CGPoint(x: r.midX, y: cy), radius: rad, startAngle: .degrees(0), endAngle: .degrees(180), clockwise: false)
        p.addQuadCurve(to: CGPoint(x: r.midX, y: r.minY), control: CGPoint(x: r.minX, y: r.minY + r.height * 0.42))
        p.closeSubpath()
        return p
    }
}

struct RoundedTriangle: Shape {
    func path(in r: CGRect) -> Path {
        let top = CGPoint(x: r.midX, y: r.minY)
        let bl = CGPoint(x: r.minX, y: r.maxY), br = CGPoint(x: r.maxX, y: r.maxY)
        var p = Path()
        p.move(to: CGPoint(x: (top.x + bl.x) / 2, y: (top.y + bl.y) / 2))
        p.addArc(tangent1End: top, tangent2End: br, radius: 20)
        p.addArc(tangent1End: br, tangent2End: bl, radius: 15)
        p.addArc(tangent1End: bl, tangent2End: top, radius: 15)
        p.closeSubpath()
        return p
    }
}

// MARK: - Pixel art

struct Sprite {
    let rows: [String]
    let colors: [Character: Color]
    var width: Int { rows.map(\.count).max() ?? 0 }
    var height: Int { rows.count }
}

struct PixelFace {
    var left: (Int, Int)
    var right: (Int, Int)
    var mouth: (Int, Int)
    var color: Color
}

enum Sprites {
    static let astronaut = Sprite(rows: [
        "......GGGGGG......",
        "....GGWWWWWWGG....",
        "...GWWWWWWWWWWG...",
        "..GWWWWWWWWWWWWG..",
        "..GWWVVVVVVVVWWG..",
        ".GWWVVVVVVVVVVWWG.",
        ".GWVVLVVVVVVVVVWG.",
        ".GWVVVVVVVVVVVVWG.",
        ".GWVVVVVVVVVVVVWG.",
        ".GWWVVVVVVVVVVWWG.",
        "..GWWVVVVVVVVWWG..",
        "..GWWWWWWWWWWWWG..",
        "...GGWWWWWWWWGG...",
        "..GWWWWWWWWWWWWG..",
        "..GWWWBBWWWWWWWG..",
        "..GWWWWWWWWWWWWG..",
        "...GGG......GGG...",
    ], colors: [
        "G": Color(white: 0.72), "W": Color(white: 0.97),
        "V": Color(red: 0.22, green: 0.27, blue: 0.38), "L": Color(red: 0.5, green: 0.6, blue: 0.75),
        "B": Color(red: 0.45, green: 0.6, blue: 0.85),
    ])
    static let astronautFace = PixelFace(left: (6, 6), right: (11, 6), mouth: (8, 9),
                                         color: Color(red: 0.88, green: 0.95, blue: 1))

    static let basket = Sprite(rows: [
        "....OOOOOOOOOO....",
        "...OCCCCCCCCCCO...",
        "..OHHHHHHHHHHHHO..",
        "..OCCCCCCCCCCCCO..",
        "..OCCCCCCCCCCCCO..",
        "..OCCCCCCCCCCCCO..",
        "..OCCCCCCCCCCCCO..",
        "..OCCCCCCCCCCCCO..",
        "..OCCCCCCCCCCCCO..",
        "..OJJJJJJJJJJJJO..",
        "..OJJJJJNNJJJJJO..",
        "..OJJJJJNNJJJJJO..",
        "..OJJJJJJJJJJJJO..",
        "...OJJJJJJJJJJO...",
        "....OOOOOOOOOO....",
        ".....OO....OO.....",
        ".....OO....OO.....",
    ], colors: [
        "O": Color(red: 0.66, green: 0.68, blue: 0.75), "C": Color(red: 0.97, green: 0.97, blue: 0.99),
        "H": Color(red: 0.9, green: 0.45, blue: 0.38), "J": Color(red: 0.32, green: 0.45, blue: 0.78),
        "N": Color(white: 0.97),
    ])
    static let basketFace = PixelFace(left: (6, 4), right: (11, 4), mouth: (8, 7), color: Color(white: 0.15))

    static let ball = Sprite(rows: [
        ".oooo.",
        "oodooo",
        "dddddd",
        "oodooo",
        ".oooo.",
    ], colors: ["o": Color(red: 0.93, green: 0.55, blue: 0.28), "d": Color(red: 0.45, green: 0.25, blue: 0.15)])

    static let fire = Sprite(rows: [
        "....r.....",
        "...rr..r..",
        "..rrr.rr..",
        "..rroorrr.",
        ".rrooyoorr",
        ".rroyyyorr",
        ".rroyyyorr",
        ".rrooyyorr",
        "..rrooorr.",
        "...rrrrr..",
    ], colors: ["r": Color(red: 0.92, green: 0.42, blue: 0.32), "o": Color(red: 0.98, green: 0.66, blue: 0.36),
                "y": Color(red: 1, green: 0.87, blue: 0.56)])

    static let water = Sprite(rows: [
        "....b.....",
        "....bb....",
        "...bbbb...",
        "...bbbb...",
        "..bbbbbb..",
        ".bbwlbbbb.",
        ".bblbbbbb.",
        ".bbbbbbbb.",
        "..bbbbbb..",
        "...bbbb...",
    ], colors: ["b": Color(red: 0.38, green: 0.62, blue: 0.9), "l": Color(red: 0.62, green: 0.8, blue: 0.97),
                "w": Color(white: 0.97)])

    static let earth = Sprite(rows: [
        ".....gg...",
        "....gg....",
        "....k.....",
        "..kkkkkk..",
        ".kkkkkkkk.",
        "kkkkkkkkkk",
        "kkkkkkkkkk",
        "kkkkkkkkkk",
        "dkkkkkkkkd",
        ".dddddddd.",
    ], colors: ["g": Color(red: 0.45, green: 0.72, blue: 0.42), "k": Color(red: 0.66, green: 0.55, blue: 0.44),
                "d": Color(red: 0.52, green: 0.42, blue: 0.34)])

    static let air = Sprite(rows: [
        "..........",
        "..........",
        "...ccc....",
        "..ccccccc.",
        ".cccccccc.",
        "cccccccccc",
        "cccccccccc",
        "cccccccccc",
        "sccccccccs",
        ".ssssssss.",
    ], colors: ["c": Color(red: 0.95, green: 0.97, blue: 1), "s": Color(red: 0.76, green: 0.82, blue: 0.9)])

    static let smallFace = PixelFace(left: (3, 5), right: (6, 5), mouth: (4, 8), color: Color(white: 0.15))
}

// MARK: - Vue du personnage

struct CharacterView: View {
    @ObservedObject var mood: Mood
    var zFloat: Bool
    @ObservedObject var lips = PomLips.shared

    /// Sa bouche s'il est en train de parler (les autres personnages à l'écran restent tranquilles).
    private var talk: PomLips.Shape? { mood.speaking ? lips.shape : nil }
    private var look: CGSize { talk?.gaze(below: mood.speechBelow) ?? mood.look }

    private let ink = Color(white: 0.13)
    private var skin: Skin { mood.skin }

    var body: some View {
        // La nouvelle série vit en continu (24 images par seconde) ; Pom ne bouge que lorsqu'il travaille.
        TimelineView(.animation(minimumInterval: skin == .classic ? nil : 1.0 / 24,
                                paused: skin == .classic ? mood.face != .working : mood.face == .sleeping)) { tl in
            let t = tl.date.timeIntervalSinceReferenceDate
            let working = mood.face == .working
            ZStack {
                figure(t)

                if mood.face == .sleeping {
                    Text("z")
                        .font(.system(size: 13, weight: .bold, design: .rounded))
                        .foregroundStyle(Color(white: 0.45))
                        .offset(x: skin.baseHit.width / 2 - 4, y: -skin.baseHit.height / 2 - (zFloat ? 8 : 0))
                        .opacity(zFloat ? 0.9 : 0.4)
                        .transition(.opacity)
                }
                if mood.attention {
                    attentionDot
                        .offset(x: skin.baseHit.width / 2 - 7, y: -skin.baseHit.height / 2 + 7)
                        .transition(.scale.combined(with: .opacity))
                }
                if working && !mood.attention {
                    thinkingDots(t)
                        .offset(x: skin.baseHit.width / 2 + 4, y: -skin.baseHit.height / 2 - skin.baseTopExtra * 0.5 - 4)
                        .transition(.opacity)
                }
            }
            .frame(width: skin.baseHit.width, height: skin.baseHit.height)
            .offset(y: working && skin == .classic ? bob(t) : 0)
            .rotationEffect(.degrees(working && skin == .classic ? sin(t * 2.2) * 2 : 0), anchor: .bottom)
            // Il parle avec tout le corps : il se grandit sur les syllabes et se balance un peu.
            .scaleEffect(x: 1 - 0.02 * sway, y: 1 + 0.04 * sway, anchor: .bottom)
            .rotationEffect(.degrees(mood.style == .pixel ? 0 : sin((talk?.t ?? 0) * 2.1) * 1.8), anchor: .bottom)
            .animation(.easeOut(duration: 0.3), value: talk == nil)
        }
        .animation(.easeInOut(duration: 0.25), value: mood.face)
        .animation(.spring(response: 0.35, dampingFraction: 0.6), value: mood.attention)
    }

    private var sway: Double { mood.style == .pixel ? 0 : talk?.open ?? 0 }

    private func bob(_ t: Double) -> CGFloat {
        switch skin {
        case .astronaut: return CGFloat(sin(t * 2) * 4)          // il flotte en apesanteur
        case .elements, .basket: return 0
        case _ where mood.style == .pixel: return CGFloat(-(abs(sin(t * 9)) * 1.6).rounded())
        default: return CGFloat(-abs(sin(t * 9)) * 1.6)          // petits rebonds en tapant
        }
    }

    @ViewBuilder private func figure(_ t: Double) -> some View {
        if skin != .classic { SerieFigure(mood: mood, t: t, talk: talk, look: look) }
        else if mood.style == .pixel { pixelFigure(t) } else { roundFigure(t) }
    }

    @ViewBuilder private func roundFigure(_ t: Double) -> some View {
        switch skin {
        case .classic: classic(t)
        case .football: football(t)
        case .cat: cat(t)
        case .wizard: wizard(t)
        case .onigiri: onigiri(t)
        case .cactus: cactus(t)
        case .astronaut: roundAstronaut(t)
        case .basket: roundBasket(t)
        case .elements: roundElements(t)
        }
    }

    private var working: Bool { mood.face == .working }

    // MARK: Pièces communes (style rond)

    private func gradient(_ a: Color, _ b: Color) -> LinearGradient {
        LinearGradient(colors: [a, b], startPoint: .top, endPoint: .bottom)
    }

    private func softShadow<V: View>(_ v: V) -> some View {
        v.shadow(color: .black.opacity(mood.hovered ? 0.24 : 0.18),
                 radius: mood.hovered ? 11 : 8, x: 0, y: mood.hovered ? 6 : 4)
    }

    private func faceOffset(_ t: Double) -> CGSize {
        switch mood.face {
        case .sleeping: return CGSize(width: 0, height: 3)
        case .working: return CGSize(width: sin(t * 1.6) * 4, height: 5)
        default: return look
        }
    }

    private func roundFace(_ t: Double, y: CGFloat = 0, spacing: CGFloat = 15, scale: CGFloat = 1,
                           color: Color? = nil) -> some View {
        let c = color ?? ink
        let off = faceOffset(t)
        return ZStack {
            if mood.face == .happy {
                HStack(spacing: spacing + 15) {
                    Circle().fill(Color(red: 1, green: 0.55, blue: 0.6).opacity(0.35)).frame(width: 10, height: 7)
                    Circle().fill(Color(red: 1, green: 0.55, blue: 0.6).opacity(0.35)).frame(width: 10, height: 7)
                }
                .offset(y: 6)
                .transition(.opacity)
            }
            VStack(spacing: 6) {
                HStack(spacing: spacing) { eye(c); eye(c) }
                mouth(c)
            }
        }
        .scaleEffect(scale)
        .offset(x: off.width, y: off.height + y)
        .animation(.interpolatingSpring(stiffness: 120, damping: 14), value: mood.look)
    }

    @ViewBuilder private func eye(_ c: Color) -> some View {
        switch mood.face {
        case .happy:
            Arc(up: true).stroke(c, style: StrokeStyle(lineWidth: 2.6, lineCap: .round))
                .frame(width: 10, height: 6).frame(height: 12)
        case .surprised:
            Circle().fill(c).frame(width: 11, height: 11).frame(height: 12)
        case .sleeping:
            Capsule().fill(c).frame(width: 10, height: 2.2).frame(height: 12)
        case .working:
            Capsule().fill(c).frame(width: 8, height: mood.blink ? 1.5 : 8).frame(height: 12)
        case .normal:
            Capsule().fill(c)
                .frame(width: 8, height: mood.blink ? 1.5 : 12)
                .animation(.easeInOut(duration: 0.08), value: mood.blink)
        }
    }

    @ViewBuilder private func mouth(_ c: Color) -> some View {
        if let talk {
            // Elle s'ouvre vers le bas dans une hauteur fixe : les yeux ne bougent pas.
            let h = 3 + 9 * talk.open
            RoundedRectangle(cornerRadius: min(h / 2, 5), style: .continuous).fill(c.opacity(0.8))
                .overlay(alignment: .bottom) {
                    Ellipse().fill(Color(red: 0.95, green: 0.5, blue: 0.53)).frame(width: 8, height: 5)
                        .offset(y: 2).opacity(max(0, min(1, (h - 6) / 3)))
                }
                .clipShape(RoundedRectangle(cornerRadius: min(h / 2, 5), style: .continuous))
                .frame(width: 7 + 7 * talk.wide, height: h)
                .frame(height: 3, alignment: .top)
        } else { restingMouth(c) }
    }

    @ViewBuilder private func restingMouth(_ c: Color) -> some View {
        switch mood.face {
        case .happy:
            Arc(up: false).stroke(c.opacity(0.75), style: StrokeStyle(lineWidth: 2.4, lineCap: .round))
                .frame(width: 14, height: 4)
        case .surprised:
            Ellipse().fill(c.opacity(0.75)).frame(width: 7, height: 8)
        case .working:
            Capsule().fill(c.opacity(0.55)).frame(width: 6, height: 3)
        case .sleeping, .normal:
            Capsule().fill(c.opacity(0.55)).frame(width: 10, height: 3)
        }
    }

    /// Un petit ordinateur portable vu de dos, posé devant lui.
    private var laptop: some View {
        VStack(spacing: 0) {
            let (top, bottom, base) = mood.macColor.tones
            RoundedRectangle(cornerRadius: 3, style: .continuous)
                .fill(gradient(top, bottom))
                .overlay(Image(systemName: "apple.logo").font(.system(size: 7)).foregroundStyle(.white.opacity(0.75)))
                .frame(width: 40, height: 24)
            Capsule().fill(base).frame(width: 52, height: 4)
        }
        .shadow(color: .black.opacity(0.2), radius: 3, y: 2)
        .transition(.move(edge: .bottom).combined(with: .opacity))
    }

    /// Petit point jaune : Claude Code attend une réponse.
    private var attentionDot: some View {
        Circle()
            .fill(gradient(Color(red: 1, green: 0.85, blue: 0.3), Color(red: 0.98, green: 0.74, blue: 0.16)))
            .frame(width: 13, height: 13)
            .overlay(Circle().strokeBorder(.white, lineWidth: 2))
            .shadow(color: .black.opacity(0.2), radius: 2, y: 1)
            .scaleEffect(zFloat ? 1.12 : 0.94)
    }

    private func thinkingDots(_ t: Double) -> some View {
        HStack(spacing: 3) {
            ForEach(0..<3) { i in
                Circle().fill(Color(white: 0.4)).frame(width: 4, height: 4)
                    .opacity(0.3 + 0.7 * max(0, sin(t * 5 - Double(i) * 0.9)))
            }
        }
        .padding(.horizontal, 6).padding(.vertical, 5)
        .background(.regularMaterial, in: Capsule())
    }

    // MARK: Bras et jambes (style rond)

    /// Petits bras et petites jambes, dessinés derrière le corps.
    /// Pendant le travail, les bras s'avancent et tapent.
    private func limbs(_ t: Double, arm: Color, leg: Color, bodyW: CGFloat = 72, bodyH: CGFloat = 66,
                       y: CGFloat = 0, arms: Bool = true, legs: Bool = true) -> some View {
        let tap = working ? sin(t * 14) * 8 : 0
        let wave = mood.hovered && !working ? 14.0 : 0
        return ZStack {
            if legs {
                HStack(spacing: bodyW * 0.18) {
                    Capsule().fill(leg).frame(width: 11, height: 16)
                    Capsule().fill(leg).frame(width: 11, height: 16)
                }
                .offset(y: y + bodyH / 2 + 2)
            }
            if arms {
                Capsule().fill(arm).frame(width: 10, height: 22)
                    .rotationEffect(.degrees(working ? -48 + tap : 22 + wave), anchor: .top)
                    .offset(x: -bodyW / 2 + 3, y: y + 8)
                Capsule().fill(arm).frame(width: 10, height: 22)
                    .rotationEffect(.degrees(working ? 48 - tap : -22 - wave), anchor: .top)
                    .offset(x: bodyW / 2 - 3, y: y + 8)
            }
        }
        .animation(.spring(response: 0.35, dampingFraction: 0.6), value: mood.hovered)
    }

    // MARK: Personnages ronds

    private func classic(_ t: Double) -> some View {
        let shape = RoundedRectangle(cornerRadius: 30, style: .continuous)
        return ZStack {
            let pom = mood.pomColor.tones
            limbs(t, arm: pom.shade, leg: pom.shade)
            softShadow(shape.fill(gradient(pom.light, pom.shade))
                .overlay(shape.strokeBorder(Color.white.opacity(mood.pomColor == .cloud ? 0.9 : 0.35), lineWidth: 1)))
                .frame(width: 72, height: 66)
            roundFace(t)
            if working { laptop.offset(y: 30) }
        }
    }

    private func football(_ t: Double) -> some View {
        let shape = RoundedRectangle(cornerRadius: 30, style: .continuous)
        // Il jongle pendant le travail, le ballon est posé à ses pieds sinon.
        let ballY: CGFloat = working ? 24 - CGFloat(abs(sin(t * 4.5))) * 40 : 26
        return ZStack {
            limbs(t, arm: Color(red: 0.9, green: 0.91, blue: 0.95), leg: Color(red: 0.22, green: 0.4, blue: 0.7))
            softShadow(shape.fill(gradient(Color(red: 0.99, green: 0.99, blue: 1), Color(red: 0.9, green: 0.91, blue: 0.95)))
                .overlay(alignment: .bottom) {
                    Rectangle().fill(gradient(Color(red: 0.3, green: 0.5, blue: 0.82), Color(red: 0.22, green: 0.4, blue: 0.7)))
                        .frame(height: 24)
                        .overlay(Text("10").font(.system(size: 11, weight: .heavy, design: .rounded))
                            .foregroundStyle(.white.opacity(0.92)).offset(y: 1))
                }
                .clipShape(shape)
                .overlay(shape.strokeBorder(Color.white.opacity(0.9), lineWidth: 1)))
                .frame(width: 72, height: 66)
            roundFace(t, y: -9)
            Image(systemName: "soccerball")
                .font(.system(size: 17))
                .foregroundStyle(Color(white: 0.2))
                .background(Circle().fill(.white).padding(1))
                .shadow(color: .black.opacity(0.2), radius: 2, y: 1)
                .rotationEffect(.degrees(working ? t * 200 : 0))
                .offset(x: 40, y: ballY)
        }
    }

    private func cat(_ t: Double) -> some View {
        let fur = gradient(Color(red: 0.99, green: 0.87, blue: 0.7), Color(red: 0.94, green: 0.73, blue: 0.52))
        let shape = RoundedRectangle(cornerRadius: 30, style: .continuous)
        let ear = { (flip: Bool) in
            ZStack {
                Triangle().fill(Color(red: 0.97, green: 0.8, blue: 0.62))
                Triangle().fill(Color(red: 1, green: 0.72, blue: 0.72)).padding(.horizontal, 5).padding(.top, 6)
            }
            .frame(width: 20, height: 18)
            .rotationEffect(.degrees(flip ? 14 : -14))
        }
        return ZStack {
            limbs(t, arm: Color(red: 0.94, green: 0.73, blue: 0.52), leg: Color(red: 0.92, green: 0.68, blue: 0.48))
            Capsule().fill(Color(red: 0.92, green: 0.68, blue: 0.48))
                .frame(width: 8, height: 30)
                .rotationEffect(.degrees(40 + (working ? sin(t * 3) * 18 : 0)), anchor: .bottom)
                .offset(x: 34, y: 10)
            ear(false).offset(x: -21, y: -33)
            ear(true).offset(x: 21, y: -33)
            softShadow(shape.fill(fur).overlay(shape.strokeBorder(Color.white.opacity(0.6), lineWidth: 1)))
                .frame(width: 72, height: 66)
            // Moustaches
            ForEach(0..<2) { i in
                let side: CGFloat = i == 0 ? -1 : 1
                VStack(spacing: 4) {
                    Capsule().fill(Color(white: 0.3, opacity: 0.5)).frame(width: 11, height: 1.2)
                        .rotationEffect(.degrees(Double(side) * 8))
                    Capsule().fill(Color(white: 0.3, opacity: 0.5)).frame(width: 11, height: 1.2)
                        .rotationEffect(.degrees(Double(side) * -8))
                }
                .offset(x: side * 29, y: 9)
            }
            Ellipse().fill(Color(red: 0.95, green: 0.55, blue: 0.6)).frame(width: 6, height: 4)
                .offset(x: faceOffset(t).width, y: 7 + faceOffset(t).height)
            roundFace(t, y: -1)
            if working { laptop.offset(y: 30) }
        }
    }

    private func wizard(_ t: Double) -> some View {
        let shape = RoundedRectangle(cornerRadius: 30, style: .continuous)
        let hatTilt = -8 + (working ? sin(t * 3) * 5 : 0)
        return ZStack {
            limbs(t, arm: Color(red: 0.84, green: 0.82, blue: 0.94), leg: Color(red: 0.24, green: 0.26, blue: 0.48))
            softShadow(shape.fill(gradient(Color(red: 0.97, green: 0.96, blue: 1), Color(red: 0.84, green: 0.82, blue: 0.94)))
                .overlay(shape.strokeBorder(Color.white.opacity(0.9), lineWidth: 1)))
                .frame(width: 72, height: 66)
            roundFace(t, y: 5)
            VStack(spacing: -3) {
                ZStack {
                    Triangle().fill(gradient(Color(red: 0.33, green: 0.36, blue: 0.62), Color(red: 0.24, green: 0.26, blue: 0.48)))
                    Image(systemName: "star.fill").font(.system(size: 8))
                        .foregroundStyle(Color(red: 1, green: 0.85, blue: 0.45)).offset(x: 2, y: 6)
                }
                .frame(width: 42, height: 38)
                Capsule().fill(Color(red: 0.24, green: 0.26, blue: 0.48)).frame(width: 62, height: 8)
            }
            .shadow(color: .black.opacity(0.15), radius: 2, y: 1)
            .rotationEffect(.degrees(hatTilt), anchor: .bottom)
            .offset(y: -47)
            if working { cauldron(t).offset(y: 34) }
        }
    }

    /// Chaudron avec des bulles qui montent.
    private func cauldron(_ t: Double) -> some View {
        ZStack {
            ForEach(0..<3) { i in
                let phase = (t * 0.8 + Double(i) / 3).truncatingRemainder(dividingBy: 1)
                Circle().fill(Color(red: 0.6, green: 0.85, blue: 0.72).opacity(1 - phase))
                    .frame(width: 5 + CGFloat(i), height: 5 + CGFloat(i))
                    .offset(x: CGFloat(i - 1) * 9, y: -10 - CGFloat(phase) * 22)
            }
            Circle().trim(from: 0, to: 0.5).fill(gradient(Color(white: 0.4), Color(white: 0.22)))
                .frame(width: 46, height: 46).offset(y: -12)
            Ellipse().fill(Color(red: 0.6, green: 0.85, blue: 0.72)).frame(width: 42, height: 7).offset(y: -12)
        }
        .frame(height: 24)
        .shadow(color: .black.opacity(0.2), radius: 3, y: 2)
        .transition(.move(edge: .bottom).combined(with: .opacity))
    }

    private func onigiri(_ t: Double) -> some View {
        let shape = RoundedTriangle()
        return ZStack {
            limbs(t, arm: Color(red: 0.9, green: 0.91, blue: 0.93), leg: Color(red: 0.86, green: 0.87, blue: 0.9), bodyW: 64, bodyH: 70)
            softShadow(shape.fill(gradient(.white, Color(red: 0.9, green: 0.91, blue: 0.93)))
                .overlay(alignment: .bottom) {
                    Rectangle().fill(gradient(Color(red: 0.2, green: 0.27, blue: 0.23), Color(red: 0.13, green: 0.18, blue: 0.15)))
                        .frame(width: 32, height: 22)
                }
                .clipShape(shape)
                .overlay(shape.stroke(Color(white: 0.82), lineWidth: 1)))
                .frame(width: 80, height: 72)
            roundFace(t, y: 2, spacing: 13, scale: 0.9)
            if working { laptop.offset(y: 32) }
        }
    }

    private func cactus(_ t: Double) -> some View {
        let green = gradient(Color(red: 0.58, green: 0.79, blue: 0.53), Color(red: 0.42, green: 0.64, blue: 0.44))
        let bloom = working ? 0.8 + 0.45 * abs(sin(t * 2)) : 1
        return ZStack {
            // Pot
            VStack(spacing: -2) {
                Capsule().fill(Color(red: 0.88, green: 0.56, blue: 0.43)).frame(width: 50, height: 8)
                RoundedRectangle(cornerRadius: 6, style: .continuous)
                    .fill(gradient(Color(red: 0.86, green: 0.52, blue: 0.4), Color(red: 0.74, green: 0.42, blue: 0.32)))
                    .frame(width: 42, height: 20)
            }
            .offset(y: 34)
            // Bras
            Capsule().fill(green).frame(width: 12, height: 22).offset(x: -25, y: -10)
            Capsule().fill(green).frame(width: 14, height: 9).offset(x: -19, y: -1)
            Capsule().fill(green).frame(width: 12, height: 20).offset(x: 25, y: -18)
            Capsule().fill(green).frame(width: 14, height: 9).offset(x: 19, y: -10)
            softShadow(Capsule().fill(green).overlay(Capsule().strokeBorder(Color.white.opacity(0.35), lineWidth: 1)))
                .frame(width: 44, height: 62).offset(y: -4)
            // Fleur : elle grandit pendant le travail
            ZStack {
                ForEach(0..<5) { i in
                    Circle().fill(Color(red: 1, green: 0.66, blue: 0.75)).frame(width: 7, height: 7)
                        .offset(y: -4).rotationEffect(.degrees(Double(i) * 72))
                }
                Circle().fill(Color(red: 1, green: 0.88, blue: 0.5)).frame(width: 5, height: 5)
            }
            .scaleEffect(bloom)
            .rotationEffect(.degrees(working ? t * 40 : 0))
            .offset(y: -38)
            roundFace(t, y: -6, spacing: 12, scale: 0.85)
        }
    }

    private func roundAstronaut(_ t: Double) -> some View {
        let shape = RoundedRectangle(cornerRadius: 30, style: .continuous)
        let visor = RoundedRectangle(cornerRadius: 16, style: .continuous)
        let tipOn = working ? sin(t * 6) > 0 : true
        let suit = Color(red: 0.85, green: 0.87, blue: 0.91)
        return ZStack {
            limbs(t, arm: suit, leg: suit, y: 2)
            Capsule().fill(Color(white: 0.72)).frame(width: 3, height: 12).offset(x: 14, y: -38)
            Circle().fill(tipOn ? Color(red: 0.95, green: 0.5, blue: 0.45) : Color(red: 0.8, green: 0.65, blue: 0.65))
                .frame(width: 7, height: 7).offset(x: 14, y: -45)
            softShadow(shape.fill(gradient(.white, Color(red: 0.88, green: 0.9, blue: 0.94)))
                .overlay(shape.strokeBorder(Color.white.opacity(0.9), lineWidth: 1)))
                .frame(width: 72, height: 66)
            visor.fill(gradient(Color(red: 0.25, green: 0.3, blue: 0.43), Color(red: 0.16, green: 0.2, blue: 0.3)))
                .overlay(alignment: .topLeading) {
                    Capsule().fill(.white.opacity(0.35)).frame(width: 10, height: 4).rotationEffect(.degrees(-25)).offset(x: 8, y: 6)
                }
                .frame(width: 54, height: 34).offset(y: -6)
            roundFace(t, y: -6, spacing: 13, scale: 0.85, color: Color(red: 0.86, green: 0.94, blue: 1))
            Circle().fill(Color(red: 0.45, green: 0.6, blue: 0.85)).frame(width: 7, height: 7).offset(x: -18, y: 20)
        }
    }

    private func roundBasket(_ t: Double) -> some View {
        let shape = RoundedRectangle(cornerRadius: 26, style: .continuous)
        let ballY: CGFloat = working ? 30 - CGFloat(abs(sin(t * 6))) * 30 : 30
        return ZStack {
            limbs(t, arm: Color(red: 0.92, green: 0.93, blue: 0.96), leg: Color(red: 0.26, green: 0.38, blue: 0.68))
            softShadow(shape.fill(gradient(Color(red: 0.99, green: 0.99, blue: 1), Color(red: 0.9, green: 0.91, blue: 0.95)))
                .overlay(alignment: .top) {
                    Rectangle().fill(Color(red: 0.9, green: 0.47, blue: 0.4)).frame(height: 7).offset(y: 9)
                }
                .overlay(alignment: .bottom) {
                    Rectangle().fill(gradient(Color(red: 0.34, green: 0.47, blue: 0.8), Color(red: 0.26, green: 0.38, blue: 0.68)))
                        .frame(height: 24)
                        .overlay(Text("23").font(.system(size: 11, weight: .heavy, design: .rounded))
                            .foregroundStyle(.white.opacity(0.92)).offset(y: 1))
                }
                .clipShape(shape)
                .overlay(shape.strokeBorder(Color.white.opacity(0.9), lineWidth: 1)))
                .frame(width: 72, height: 66)
            roundFace(t, y: -6)
            Image(systemName: "basketball.fill")
                .font(.system(size: 17))
                .foregroundStyle(Color(red: 0.42, green: 0.24, blue: 0.14), Color(red: 0.93, green: 0.57, blue: 0.3))
                .shadow(color: .black.opacity(0.2), radius: 2, y: 1)
                .offset(x: 42, y: ballY)
        }
    }

    private func roundElements(_ t: Double) -> some View {
        HStack(alignment: .bottom, spacing: 8) {
            ForEach(0..<4) { i in
                let hop = working ? CGFloat(abs(sin(t * 6 - Double(i) * 0.8))) * 8 : 0
                element(i, t).offset(y: -hop)
            }
        }
        .frame(width: 144, height: 48, alignment: .bottom)
    }

    /// Un des quatre petits élémentaires : 0 feu, 1 eau, 2 terre, 3 air.
    @ViewBuilder private func element(_ i: Int, _ t: Double) -> some View {
        let tones: [(Color, Color, Color)] = [
            (Color(red: 1, green: 0.72, blue: 0.45), Color(red: 0.93, green: 0.48, blue: 0.35), Color(red: 0.85, green: 0.42, blue: 0.3)),
            (Color(red: 0.62, green: 0.8, blue: 0.97), Color(red: 0.4, green: 0.6, blue: 0.88), Color(red: 0.35, green: 0.52, blue: 0.8)),
            (Color(red: 0.72, green: 0.6, blue: 0.48), Color(red: 0.55, green: 0.44, blue: 0.34), Color(red: 0.48, green: 0.38, blue: 0.3)),
            (Color.white, Color(red: 0.86, green: 0.9, blue: 0.96), Color(red: 0.78, green: 0.83, blue: 0.9)),
        ]
        let (a, b, limb) = tones[i]
        ZStack {
            HStack(spacing: 5) {
                Capsule().fill(limb).frame(width: 6, height: 8)
                Capsule().fill(limb).frame(width: 6, height: 8)
            }
            .offset(y: 19)
            Capsule().fill(limb).frame(width: 5, height: 10).rotationEffect(.degrees(working ? -40 : 25), anchor: .top).offset(x: -14, y: 6)
            Capsule().fill(limb).frame(width: 5, height: 10).rotationEffect(.degrees(working ? 40 : -25), anchor: .top).offset(x: 14, y: 6)
            Group {
                switch i {
                case 0, 1: Drop().fill(gradient(a, b)).frame(width: 28, height: 36)
                case 2:
                    ZStack {
                        RoundedRectangle(cornerRadius: 11, style: .continuous).fill(gradient(a, b)).frame(width: 30, height: 26).offset(y: 5)
                        Capsule().fill(Color(red: 0.5, green: 0.72, blue: 0.45)).frame(width: 3, height: 9).offset(y: -11)
                        Ellipse().fill(Color(red: 0.55, green: 0.78, blue: 0.5)).frame(width: 9, height: 5)
                            .rotationEffect(.degrees(-25)).offset(x: 5, y: -15)
                    }
                    .frame(width: 30, height: 36)
                default:
                    ZStack {
                        Circle().fill(a).frame(width: 18, height: 18).offset(x: -6, y: 0)
                        Circle().fill(a).frame(width: 20, height: 20).offset(x: 5, y: -3)
                        Capsule().fill(gradient(a, b)).frame(width: 32, height: 16).offset(y: 8)
                    }
                    .frame(width: 32, height: 36)
                }
            }
            .shadow(color: .black.opacity(0.14), radius: 3, y: 2)
            roundFace(t, y: 6, spacing: 9, scale: 0.45)
        }
        .frame(width: 32, height: 44)
    }

    // MARK: Personnages pixel art

    private func drawSprite(_ c: GraphicsContext, _ s: Sprite, at o: CGPoint, px: CGFloat) {
        // Une seule forme par couleur : pas de fines lignes entre les pixels.
        var paths: [Character: Path] = [:]
        for (y, row) in s.rows.enumerated() {
            for (x, ch) in row.enumerated() where ch != "." {
                paths[ch, default: Path()].addRect(CGRect(x: o.x + CGFloat(x) * px, y: o.y + CGFloat(y) * px,
                                                          width: px, height: px))
            }
        }
        for (ch, p) in paths {
            if let col = s.colors[ch] { c.fill(p, with: .color(col)) }
        }
    }

    private func drawPixelFace(_ c: GraphicsContext, _ f: PixelFace, at o: CGPoint, px: CGFloat, t: Double,
                               block b: Int = 1) {
        var dx = 0, dy = 0
        switch mood.face {
        case .working: dx = Int(sin(t * 1.6).rounded()); dy = 1
        case .sleeping: break
        default:
            dx = max(-1, min(1, Int((look.width / 3.5).rounded())))
            dy = max(-1, min(1, Int((look.height / 3).rounded())))
        }
        // (ax, ay) : point d'ancrage en cases ; (rx, ry) : décalage en blocs.
        func dot(_ a: (Int, Int), _ rx: Int, _ ry: Int, _ col: Color) {
            let x = CGFloat(a.0 + (rx + dx) * b), y = CGFloat(a.1 + (ry + dy) * b)
            c.fill(Path(CGRect(x: o.x + x * px, y: o.y + y * px, width: CGFloat(b) * px, height: CGFloat(b) * px)),
                   with: .color(col))
        }
        for e in [f.left, f.right] {
            switch mood.face {
            case .normal: if mood.blink { dot(e, 0, 1, f.color) } else { dot(e, 0, 0, f.color); dot(e, 0, 1, f.color) }
            case .happy: dot(e, -1, 1, f.color); dot(e, 0, 0, f.color); dot(e, 1, 1, f.color)
            case .surprised: dot(e, 0, 0, f.color); dot(e, 1, 0, f.color); dot(e, 0, 1, f.color); dot(e, 1, 1, f.color)
            case .sleeping: dot(e, 0, 1, f.color); dot(e, 1, 1, f.color)
            case .working: dot(e, 0, 1, f.color)
            }
        }
        let m = f.mouth
        let mc = f.color.opacity(0.7)
        if let talk {
            let rows = talk.open > 0.6 ? 3 : talk.open > 0.22 ? 2 : 1
            for y in 0..<rows {
                for x in (talk.wide > 0.55 && rows > 1 ? -1...2 : 0...1) where !(y == rows - 1 && rows > 1 && (x < 0 || x > 1)) {
                    dot(m, x, y, mc)
                }
            }
            return
        }
        switch mood.face {
        case .happy:
            dot(m, -1, 0, mc); dot(m, 0, 1, mc); dot(m, 1, 1, mc); dot(m, 2, 0, mc)
            let pink = Color(red: 1, green: 0.6, blue: 0.65).opacity(0.6)
            dot(f.left, -1, 2, pink); dot(f.right, 1, 2, pink)
        case .surprised: dot(m, 0, 0, mc); dot(m, 1, 0, mc); dot(m, 0, 1, mc); dot(m, 1, 1, mc)
        default: dot(m, 0, 0, mc); dot(m, 1, 0, mc)
        }
    }

    /// Dessin pixel art de chaque personnage (sprites fins, pixels de 2 points).
    @ViewBuilder private func pixelFigure(_ t: Double) -> some View {
        switch skin {
        case .classic: pixelChar(t, PixelArt.classic(mood.pomColor), PixelArt.classicFace) { laptopProp(t) }
        case .football:
            pixelChar(t, PixelArt.football, PixelArt.footballFace) {
                spriteView(PixelArt.soccerBall)
                    .offset(x: 40, y: working ? 22 - (CGFloat(abs(sin(t * 4.5))) * 40 / 2).rounded() * 2 : 24)
            }
        case .cat:
            pixelChar(t, PixelArt.cat, PixelArt.catFace, behind: {
                spriteView(PixelArt.catTail)
                    .rotationEffect(.degrees(working ? sin(t * 3) * 12 : 0), anchor: .bottomLeading)
                    .offset(x: 36, y: 8)
            }) { laptopProp(t) }
        case .wizard:
            pixelChar(t, PixelArt.wizard, PixelArt.wizardFace) {
                if working { spriteView(PixelArt.cauldron).offset(y: 36).transition(.move(edge: .bottom).combined(with: .opacity)) }
            }
        case .onigiri: pixelChar(t, PixelArt.onigiri, PixelArt.onigiriFace) { laptopProp(t) }
        case .cactus:
            pixelChar(t, PixelArt.cactus, PixelArt.cactusFace) {
                spriteView(PixelArt.cactusFlower)
                    .scaleEffect(working ? 1 + (abs(sin(t * 2)) * 2).rounded() * 0.2 : 1)
                    .offset(y: -skin.baseHit.height / 2 - 2)
            }
        case .astronaut:
            pixelChar(t, PixelArt.astronaut, PixelArt.astronautFace, behind: {
                let tipOn = working ? sin(t * 6) > 0 : true
                VStack(spacing: 0) {
                    Rectangle().fill(tipOn ? Color(red: 0.95, green: 0.5, blue: 0.45) : Color(red: 0.8, green: 0.65, blue: 0.65))
                        .frame(width: 6, height: 4)
                    Rectangle().fill(Color(white: 0.7)).frame(width: 2, height: 8)
                }
                .offset(x: 12, y: -skin.baseHit.height / 2 - 2)
            }) { EmptyView() }
        case .basket:
            pixelChar(t, PixelArt.basket, PixelArt.basketFace) {
                spriteView(PixelArt.basketball)
                    .offset(x: 42, y: 26 - ((working ? CGFloat(abs(sin(t * 6))) * 28 : 0) / 2).rounded() * 2)
            }
        case .elements:
            Canvas { c, size in
                let px: CGFloat = 2
                let team = [PixelArt.fire, PixelArt.water, PixelArt.earth, PixelArt.air]
                let gap: CGFloat = 6
                let total = team.reduce(0) { $0 + CGFloat($1.width) * px } + 3 * gap
                var x = (size.width - total) / 2
                for (i, s) in team.enumerated() {
                    let hop = working ? (abs(sin(t * 6 - Double(i) * 0.8)) * 3).rounded() * 2 : 0
                    let o = CGPoint(x: x, y: size.height - CGFloat(s.height) * px - CGFloat(hop) * px)
                    drawSprite(c, s, at: o, px: px)
                    drawPixelFace(c, PixelArt.smallFace, at: o, px: px, t: t)
                    x += CGFloat(s.width) * px + gap
                }
            }
            .frame(width: 150, height: 48)
            .shadow(color: .black.opacity(mood.hovered ? 0.22 : 0.14), radius: 3, y: 2)
        }
    }

    /// Un personnage pixel : son sprite aligné en bas de sa zone, son visage animé, et ses accessoires.
    private func pixelChar<Front: View, Back: View>(_ t: Double, _ s: Sprite, _ face: PixelFace,
                                                    @ViewBuilder behind: () -> Back,
                                                    @ViewBuilder front: () -> Front) -> some View {
        let px: CGFloat = 2
        let w = CGFloat(s.width) * px, h = CGFloat(s.height) * px
        let box = CGSize(width: max(skin.baseHit.width, w), height: skin.baseHit.height + skin.baseTopExtra)
        return ZStack {
            behind()
            Canvas { c, _ in
                drawSprite(c, s, at: .zero, px: px)
                drawPixelFace(c, face, at: .zero, px: px, t: t, block: 2)
            }
            .frame(width: w, height: h)
            .shadow(color: .black.opacity(mood.hovered ? 0.22 : 0.14), radius: 3, y: 2)
            .offset(y: (box.height - h) / 2 - skin.baseTopExtra / 2)
            front()
        }
        .frame(width: box.width, height: skin.baseHit.height)
    }

    private func pixelChar<Front: View>(_ t: Double, _ s: Sprite, _ face: PixelFace,
                                        @ViewBuilder front: () -> Front) -> some View {
        pixelChar(t, s, face, behind: { EmptyView() }, front: front)
    }

    private func spriteView(_ s: Sprite, px: CGFloat = 2) -> some View {
        Canvas { c, _ in drawSprite(c, s, at: .zero, px: px) }
            .frame(width: CGFloat(s.width) * px, height: CGFloat(s.height) * px)
            .shadow(color: .black.opacity(0.15), radius: 2, y: 1)
    }

    /// Le Mac en pixels, aux couleurs choisies.
    @ViewBuilder private func laptopProp(_ t: Double) -> some View {
        if working {
            let (top, bottom, base) = mood.macColor.tones
            let s = Sprite(rows: PixelArt.laptop.rows,
                           colors: ["S": top, "s": bottom, "b": base, "h": .white.opacity(0.8)])
            spriteView(s).offset(y: 30).transition(.move(edge: .bottom).combined(with: .opacity))
        }
    }
}
