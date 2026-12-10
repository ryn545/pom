import SwiftUI

/// Sprites pixel dessinés à la main (footballeur, basketteur, 4 éléments).
/// Les grilles viennent de pixelart/ (voir HandSpritesData.swift).
struct HandSprite {
    struct Box { let x: Int, y: Int, w: Int, h: Int }
    let rows: [String]
    let palette: [Character: Color]
    let eyes: [Box]
    let eyeFill: Character
    let mouth: Box
    let mouthFill: Character

    var width: Int { rows.map(\.count).max() ?? 0 }
    var height: Int { rows.count }

    /// Grille modifiable, avec l'expression demandée appliquée.
    func grid(face: Face, blink: Bool, hovered: Bool) -> [[Character]] {
        var g = rows.map { Array($0) }
        func put(_ x: Int, _ y: Int, _ c: Character) {
            guard y >= 0, y < g.count, x >= 0, x < g[y].count else { return }
            g[y][x] = c
        }
        func fill(_ b: Box, _ c: Character) {
            for y in b.y..<b.y+b.h { for x in b.x..<b.x+b.w { put(x, y, c) } }
        }
        let closed = blink || face == .sleeping
        let happy = hovered || face == .happy
        if closed || happy {
            for e in eyes {
                fill(e, eyeFill)
                // Paupière fermée en bas, ou petit arc rieur un cran plus haut.
                let y = closed && !happy ? e.y + e.h - 1 : e.y + e.h - 2
                for x in e.x..<e.x+e.w { put(x, max(e.y, y), "E") }
                if happy && !closed { put(e.x - 1, max(e.y, y) + 1, "E"); put(e.x + e.w, max(e.y, y) + 1, "E") }
            }
        }
        let m = mouth
        if happy || face == .surprised {
            fill(m, mouthFill)
            let shape = face == .surprised && !happy ? [".kk.", "kmmk", ".kk."] : ["kkkk", "kmmk", ".kk."]
            for (j, line) in shape.enumerated() {
                for (i, c) in line.enumerated() where c != "." { put(m.x + i, m.y + j, c) }
            }
        }
        return g
    }
}

/// Dessine un ou plusieurs sprites dans le cadre du personnage, alignés en bas.
struct HandPixelFigure: View {
    @ObservedObject var mood: Mood
    let t: Double
    var working: Bool

    var body: some View {
        let skin = mood.skin
        Canvas { context, size in
            switch skin {
            case .elements:
                drawElements(context, size)
            case .basket:
                drawPlayer(.basket, context, size)
            default:
                drawPlayer(.football, context, size)
            }
        }
        .frame(width: skin.baseHit.width, height: skin.baseHit.height)
        .accessibilityLabel(skin.nickname)
    }

    private func mouthColor(_ s: HandSprite) -> Color { s.palette["m"] ?? s.palette["k"] ?? .black }

    private func paint(_ s: HandSprite, _ ctx: GraphicsContext, cell: CGFloat, origin: CGPoint) {
        var pal = s.palette
        if pal["m"] == nil { pal["m"] = mouthColor(s) }
        let g = s.grid(face: mood.face, blink: mood.blink, hovered: mood.hovered)
        for (y, row) in g.enumerated() {
            for (x, c) in row.enumerated() {
                guard c != ".", c != " ", let color = pal[c] else { continue }
                // Un léger débord évite les fines lignes entre cellules.
                let r = CGRect(x: origin.x + CGFloat(x) * cell, y: origin.y + CGFloat(y) * cell,
                               width: cell + 0.3, height: cell + 0.3)
                ctx.fill(Path(r), with: .color(color))
            }
        }
    }

    private func drawPlayer(_ s: HandSprite, _ ctx: GraphicsContext, _ size: CGSize) {
        let cell = min(size.height / CGFloat(s.height), size.width / CGFloat(s.width), 1.75)
        let w = CGFloat(s.width) * cell, h = CGFloat(s.height) * cell
        let origin = CGPoint(x: ((size.width - w) / 2).rounded(), y: (size.height - h).rounded())
        paint(s, ctx, cell: cell, origin: origin)
        if working { laptop(ctx, cell: cell, centerX: origin.x + w / 2, bottom: size.height) }
    }

    /// Petit Mac pixel posé devant le joueur, aux couleurs choisies.
    private func laptop(_ ctx: GraphicsContext, cell: CGFloat, centerX: CGFloat, bottom: CGFloat) {
        let (top, low, base) = mood.macColor.tones
        let edge = Color(red: 0.17, green: 0.13, blue: 0.12)
        func block(_ x: Int, _ y: Int, _ w: Int, _ h: Int, _ c: Color) {
            let r = CGRect(x: centerX + CGFloat(x) * cell, y: bottom + CGFloat(y) * cell,
                           width: CGFloat(w) * cell + 0.3, height: CGFloat(h) * cell + 0.3)
            ctx.fill(Path(r), with: .color(c))
        }
        // Capot (contour, deux tons), socle, puis la petite marque claire au centre.
        block(-10, -14, 20, 12, edge)
        block(-9, -13, 18, 5, top)
        block(-9, -8, 18, 5, low)
        block(-12, -3, 24, 3, edge)
        block(-11, -2, 22, 1, base)
        block(0, -10, 1, 2, Color.white.opacity(0.85))
    }

    private func drawElements(_ ctx: GraphicsContext, _ size: CGSize) {
        let sprites: [HandSprite] = [.fire, .water, .earth, .air]
        let gap = 3
        let totalW = sprites.map(\.width).reduce(0, +) + gap * (sprites.count - 1)
        let maxH = sprites.map(\.height).max() ?? 1
        let hopRoom: CGFloat = working ? 4 : 0
        let cell = min((size.height - hopRoom) / CGFloat(maxH), size.width / CGFloat(totalW), 1.75)
        var x = ((size.width - CGFloat(totalW) * cell) / 2).rounded()
        for (i, s) in sprites.enumerated() {
            let h = CGFloat(s.height) * cell
            var y = size.height - h
            if working {
                // Petits sauts décalés, doux.
                let phase = t * 5 - Double(i) * 0.9
                y -= CGFloat(max(0, sin(phase))) * 4
            } else {
                // Respiration très légère, chacun à son rythme.
                y -= CGFloat((sin(t * 1.4 + Double(i) * 1.3) + 1) * 0.5)
            }
            paint(s, ctx, cell: cell, origin: CGPoint(x: x, y: y.rounded()))
            x += CGFloat(s.width + gap) * cell
        }
    }
}
