import SwiftUI
import AppKit
import ImageIO

// MARK: - Nouvelle série (tous les thèmes sauf Pom)
//
// Les corps sont dessinés à l'avance (dossier serie/, une image par instant de la boucle, en rond doux et en pixel).
// Le visage, lui, est dessiné ici, pour suivre l'humeur de Pom : yeux qui suivent la souris, clignement, joie, surprise, sommeil.
// Unité de dessin : la grille de 100 unités de la planche (1 unité = `unit` points).

enum Serie {
    struct Spot: Decodable { let x, y, gap, s: Double; let blush, mouth, cat: Bool }
    struct Moment: Decodable { let faces: [Spot]; let front: Bool; let rise, sx, sy: Double }
    struct Meta: Decodable { let width: Int; let frames: Int; let scale: Int; let pad: Int; let `static`: Moment; let loop: [Moment] }

    /// Images d'un thème dans un style : pose fixe puis les instants de la boucle.
    final class Pack {
        let meta: Meta
        let still: CGImage?
        let stillFront: CGImage?
        let back: [CGImage?]
        let front: [CGImage?]

        init?(folder: URL, pixel: Bool) {
            guard let data = try? Data(contentsOf: folder.appendingPathComponent("faces.json")),
                  let meta = try? JSONDecoder().decode(Meta.self, from: data) else { return nil }
            let ext = pixel ? "png" : "webp"
            func load(_ name: String) -> CGImage? {
                let url = folder.appendingPathComponent("\(name).\(ext)")
                guard let src = CGImageSourceCreateWithURL(url as CFURL, nil) else { return nil }
                return CGImageSourceCreateImageAtIndex(src, 0, nil)
            }
            self.meta = meta
            still = load("s")
            stillFront = meta.static.front ? load("fs") : nil
            back = (0..<meta.frames).map { load(String(format: "%02d", $0)) }
            front = (0..<meta.frames).map { meta.loop[$0].front ? load(String(format: "f%02d", $0)) : nil }
        }
    }

    private static var packs: [String: Pack] = [:]

    static func pack(_ skin: Skin, pixel: Bool) -> Pack? {
        let key = skin.rawValue + (pixel ? "-pixel" : "-round")
        if let p = packs[key] { return p }
        guard let root = Bundle.main.resourceURL?.appendingPathComponent("serie") else { return nil }
        let p = Pack(folder: root.appendingPathComponent(skin.rawValue).appendingPathComponent(pixel ? "pixel" : "round"),
                     pixel: pixel)
        packs[key] = p
        return p
    }

    /// Points par unité de dessin.
    static func unit(_ skin: Skin) -> CGFloat { skin == .elements ? 0.68 : 0.9 }

    /// Bas du personnage (en unités), posé sur le bas de la zone.
    static func ground(_ skin: Skin) -> CGFloat {
        switch skin {
        case .football: return 94
        case .cat: return 94.5
        case .wizard: return 97
        case .onigiri: return 93
        case .cactus: return 95
        case .astronaut: return 96.5
        case .basket: return 88
        default: return 94
        }
    }

    /// Haut du personnage au repos (en unités).
    static func top(_ skin: Skin) -> CGFloat {
        switch skin {
        case .football: return 9.5
        case .cat: return 26.5
        case .wizard: return 8
        case .onigiri: return 11
        case .cactus: return 6.5
        case .astronaut: return 10
        case .basket: return 7
        default: return 3.5
        }
    }

    /// Ce qui monte au-dessus du repos pendant l'animation (carton levé, saut, flottement), en unités.
    static func rise(_ skin: Skin) -> CGFloat {
        switch skin {
        case .football: return 8.5
        case .wizard, .astronaut: return 3
        case .onigiri: return 6
        case .elements: return 2.5
        default: return 0
        }
    }

    /// Durée d'un tour de boucle (32 instants de 55 ms, comme les animations de la planche).
    static let period = 1.76
}

struct SerieFigure: View {
    @ObservedObject var mood: Mood
    let t: Double
    var talk: PomLips.Shape? = nil
    let look: CGSize

    var body: some View {
        let skin = mood.skin
        let pixel = mood.style == .pixel
        let u = Serie.unit(skin)
        if let pack = Serie.pack(skin, pixel: pixel) {
            let w = CGFloat(pack.meta.width)
            let asleep = mood.face == .sleeping
            let speed = mood.face == .working ? 1.6 : 1.0
            let phase = (t * speed / Serie.period).truncatingRemainder(dividingBy: 1)
            let i = min(pack.meta.frames - 1, Int(phase * Double(pack.meta.frames)))
            let moment = asleep ? pack.meta.static : pack.meta.loop[i]
            let back = asleep ? pack.still : pack.back[i]
            let front = asleep ? pack.stillFront : pack.front[i]
            let rise = pixel ? moment.rise.rounded() : moment.rise
            Canvas { ctx, size in
                let k = size.width / w
                let pad = CGFloat(pack.meta.pad)
                let imgRect = CGRect(x: -pad * k, y: -pad * k, width: (w + 2 * pad) * k, height: (100 + 2 * pad) * k)
                func draw(_ img: CGImage?) {
                    guard let img else { return }
                    ctx.draw(Image(decorative: img, scale: 1).interpolation(pixel ? .none : .high), in: imgRect)
                }
                draw(back)
                var face = SerieFace(ctx: ctx, k: k, mood: mood.face, blink: mood.blink, look: look, t: t, talk: talk)
                for spot in moment.faces { pixel ? face.pixel(spot) : face.round(spot) }
                draw(front)
            }
            .frame(width: w * u, height: 100 * u)
            .scaleEffect(x: moment.sx, y: moment.sy, anchor: UnitPoint(x: 0.5, y: Serie.ground(skin) / 100))
            .offset(y: -rise * u)
            .shadow(color: .black.opacity(mood.hovered ? 0.2 : 0.13), radius: 3, y: 2)
            // Le bas du dessin (ground) se pose sur le bas de la zone.
            .frame(width: skin.baseHit.width, height: skin.baseHit.height, alignment: .bottom)
            .offset(y: (100 - Serie.ground(skin)) * u)
            .accessibilityLabel(skin.nickname)
        } else {
            Color.clear.frame(width: skin.baseHit.width, height: skin.baseHit.height)
        }
    }
}

/// Visages de la série, selon l'humeur. En rond doux : deux ovales et un petit trait. En pixel : posés pixel par pixel.
private struct SerieFace {
    let ctx: GraphicsContext
    let k: CGFloat
    let mood: Face
    let blink: Bool
    let look: CGSize
    let t: Double
    let talk: PomLips.Shape?

    private static func rgb(_ r: Double, _ g: Double, _ b: Double) -> Color { Color(red: r / 255, green: g / 255, blue: b / 255) }
    private let eyeInk = SerieFace.rgb(43, 38, 38)
    private let mouthInk = SerieFace.rgb(92, 58, 52)
    private let ink = SerieFace.rgb(43, 42, 46)
    private let blush = SerieFace.rgb(235, 163, 160)

    private var closed: Bool { mood == .sleeping || blink }

    /// Où regardent les yeux, en unités.
    private var gaze: CGSize {
        if mood == .working { return CGSize(width: sin(t * 1.6) * 1.2, height: 1.2) }
        if mood == .sleeping { return .zero }
        return CGSize(width: max(-1.8, min(1.8, look.width * 0.26)), height: max(-1.4, min(1.4, look.height * 0.26)))
    }

    private func r(_ x: Double, _ y: Double, _ w: Double, _ h: Double) -> CGRect {
        CGRect(x: x * k, y: y * k, width: w * k, height: h * k)
    }

    // MARK: Rond doux

    func round(_ f: Spot) {
        let s = f.s, g = gaze
        for ex in [f.x - f.gap, f.x + f.gap] {
            if closed {
                ctx.fill(Path(roundedRect: r(ex - 2.7 * s, f.y - 0.6, 5.4 * s, 1.3), cornerRadius: 0.6 * k), with: .color(eyeInk))
            } else if mood == .happy {
                var p = Path()
                p.move(to: CGPoint(x: (ex - 2.4 * s) * k, y: (f.y + 1.2 * s) * k))
                p.addQuadCurve(to: CGPoint(x: (ex + 2.4 * s) * k, y: (f.y + 1.2 * s) * k),
                               control: CGPoint(x: ex * k, y: (f.y - 3.0 * s) * k))
                ctx.stroke(p, with: .color(eyeInk), style: StrokeStyle(lineWidth: 1.5 * s * k, lineCap: .round))
            } else {
                let (rx, ry) = mood == .surprised ? (3.0 * s, 4.4 * s) : (2.6 * s, 3.9 * s)
                ctx.fill(Path(ellipseIn: r(ex + g.width - rx, f.y + g.height - ry, 2 * rx, 2 * ry)), with: .color(eyeInk))
            }
        }
        guard f.mouth || f.cat else { return }
        let my = f.y + (f.cat ? 4.6 : 4.6 * s)
        let ms = f.cat ? 1.0 : s
        if let talk {
            let half = (1.9 + 1.5 * talk.wide) * ms, h = (1.6 + 4.6 * talk.open) * ms
            ctx.fill(Path(roundedRect: r(f.x - half, my, 2 * half, h), cornerRadius: min(h / 2, 2.4 * ms) * k), with: .color(mouthInk))
            return
        }
        switch mood {
        case .happy:
            var p = Path()
            p.move(to: CGPoint(x: (f.x - 3.0 * ms) * k, y: my * k))
            p.addQuadCurve(to: CGPoint(x: (f.x + 3.0 * ms) * k, y: my * k), control: CGPoint(x: f.x * k, y: (my + 5.2 * ms) * k))
            p.closeSubpath()
            ctx.fill(p, with: .color(mouthInk))
        case .surprised:
            ctx.fill(Path(ellipseIn: r(f.x - 1.6 * ms, my - 0.4 * ms, 3.2 * ms, 3.8 * ms)), with: .color(mouthInk))
        default:
            let half = mood == .sleeping ? 1.8 : 2.6
            ctx.fill(Path(roundedRect: r(f.x - half * ms, my, 2 * half * ms, 1.6 * ms), cornerRadius: 0.8 * ms * k),
                     with: .color(mouthInk))
        }
    }

    // MARK: Pixel

    /// Pixels du visage, posés comme dans la planche : un pixel est pris si son centre tombe dans la forme.
    private struct Grid {
        var cells: [Int: Color] = [:]
        let w = 400
        mutating func put(_ x: Int, _ y: Int, _ c: Color) { cells[y * w + x] = c }

        mutating func ellipse(_ cx: Double, _ cy: Double, _ rx: Double, _ ry: Double, _ c: Color, lowerHalf: Bool = false) {
            for y in Int((cy - ry).rounded(.down))...Int((cy + ry).rounded(.up)) {
                for x in Int((cx - rx).rounded(.down))...Int((cx + rx).rounded(.up)) {
                    let px = Double(x) + 0.5, py = Double(y) + 0.5
                    let dx = (px - cx) / rx, dy = (py - cy) / ry
                    if dx * dx + dy * dy <= 1, !lowerHalf || py >= cy { put(x, y, c) }
                }
            }
        }

        mutating func rect(_ x0: Double, _ y0: Double, _ x1: Double, _ y1: Double, _ c: Color) {
            for y in Int(y0.rounded(.down))...Int(y1.rounded(.up)) {
                for x in Int(x0.rounded(.down))...Int(x1.rounded(.up)) {
                    let px = Double(x) + 0.5, py = Double(y) + 0.5
                    if px >= x0, px <= x1, py >= y0, py <= y1 { put(x, y, c) }
                }
            }
        }

        /// Arc d'ellipse épais, comme ImageDraw.arc (angles en degrés, sens horaire depuis 3 h).
        mutating func arc(_ x0: Double, _ y0: Double, _ x1: Double, _ y1: Double, _ a0: Double, _ a1: Double,
                          width: Double, _ c: Color) {
            let cx = (x0 + x1) / 2, cy = (y0 + y1) / 2, rx = (x1 - x0) / 2, ry = (y1 - y0) / 2
            for y in Int(y0.rounded(.down))...Int(y1.rounded(.up)) {
                for x in Int(x0.rounded(.down))...Int(x1.rounded(.up)) {
                    let px = Double(x) + 0.5, py = Double(y) + 0.5
                    let ox = (px - cx) / rx, oy = (py - cy) / ry
                    let ix = (px - cx) / max(0.1, rx - width), iy = (py - cy) / max(0.1, ry - width)
                    guard ox * ox + oy * oy <= 1, ix * ix + iy * iy >= 1 else { continue }
                    var a = atan2((py - cy) / ry, (px - cx) / rx) * 180 / .pi
                    if a < 0 { a += 360 }
                    if a >= a0, a <= a1 { put(x, y, c) }
                }
            }
        }
    }

    func pixel(_ f: Spot) {
        var g = Grid()
        let s = f.s
        let look = CGSize(width: gaze.width.rounded(), height: gaze.height.rounded())
        if f.blush {
            for bx in [f.x - f.gap - 5 * s, f.x + f.gap + 5 * s] { g.ellipse(bx, f.y + 4.5 * s, 3.2 * s, 1.8 * s, blush) }
        }
        for ex in [f.x - f.gap, f.x + f.gap] {
            if closed {
                g.rect(ex - 2.7 * s, f.y - 0.6, ex + 2.7 * s, f.y + 0.7, ink)
            } else if mood == .happy {
                g.arc(ex - 3 * s, f.y - 1.5 * s, ex + 3 * s, f.y + 4 * s, 195, 345, width: 1.5, ink)
            } else {
                let ex2 = ex + look.width, ey = f.y + look.height
                let (rx, ry) = mood == .surprised ? (3.0 * s, 4.2 * s) : (2.7 * s, 3.7 * s)
                g.ellipse(ex2, ey, rx, ry, ink)
                g.ellipse(ex2 - 0.9 * s, ey - 1.4 * s, 1.0 * s, 1.0 * s, .white)
            }
        }
        if let talk, f.mouth || f.cat {
            let ms = f.cat ? 1.0 : s, ry = (0.8 + 2.3 * talk.open) * ms
            g.ellipse(f.x, f.y + 3.4 * ms + ry, (2 + 1.7 * talk.wide) * ms, ry, ink)
        } else if f.cat {
            let cy = f.y + 3
            if mood == .surprised {
                g.ellipse(f.x, cy + 2, 1.6, 2.0, ink)
            } else {
                for (x, y) in [(-4, 0), (-3, 1), (-2, 2), (-1, 1), (0, 0), (1, 1), (2, 2), (3, 1), (4, 0)] {
                    g.rect(f.x + Double(x) - 0.5, cy + Double(y) + 0.5, f.x + Double(x) + 0.5, cy + Double(y) + 1.5, ink)
                }
            }
        } else if f.mouth {
            switch mood {
            case .happy: g.ellipse(f.x, f.y + 3.4 * s, 3.6 * s, 3.4 * s, ink, lowerHalf: true)
            case .surprised: g.ellipse(f.x, f.y + 5 * s, 1.7 * s, 2.1 * s, ink)
            default: g.arc(f.x - 4 * s, f.y + 1.5 * s, f.x + 4 * s, f.y + 6 * s, 20, 160, width: max(1.2 * s, 1.5), ink)
            }
        }
        for (key, c) in g.cells {
            let x = key % g.w, y = key / g.w
            ctx.fill(Path(r(Double(x), Double(y), 1, 1)), with: .color(c))
        }
    }

    typealias Spot = Serie.Spot
}
