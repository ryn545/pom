import SwiftUI
import AppKit

/// Original chibi companions. The two looks share the same silhouettes and palette.
struct ChibiFigure: View {
    @ObservedObject var mood: Mood
    let t: Double
    var working: Bool

    var body: some View {
        let skin = mood.skin
        let extra = skin.baseTopExtra
        ZStack {
            if skin == .classic {
                EmptyView()
            } else if mood.style == .pixel && [.football, .basket, .elements].contains(skin) {
                HandPixelFigure(mood: mood, t: t, working: working)
            } else {
                Canvas { context, size in
                    var art = ChibiArtist(context: context, size: size, pixel: mood.style == .pixel,
                                          face: mood.face, look: mood.look, blink: mood.blink,
                                          hovered: mood.hovered, working: working, time: t,
                                          macTones: mood.macColor.tones, skin: skin)
                    art.draw()
                }
                if working && mood.style == .round && (skin == .cat || skin == .onigiri) {
                    Image(systemName: "apple.logo")
                        .font(.system(size: 8, weight: .regular))
                        .foregroundStyle(.white)
                        .position(x: skin.baseHit.width / 2,
                                  y: skin.baseHit.height + extra - 28)
                        .allowsHitTesting(false)
                }
            }
        }
        .frame(width: skin.baseHit.width, height: skin.baseHit.height + extra)
        .frame(width: skin.baseHit.width, height: skin.baseHit.height, alignment: .bottom)
        .accessibilityLabel(skin.nickname)
    }
}

private struct ChibiArtist {
    struct Palette {
        var edge: Color
        var shade: Color
        var base: Color
        var light: Color
        var shine: Color
        var blush: Color
        var accent: Color
        var accentShade: Color
        var eye: Color
    }
    struct Cell: Hashable { let x: Int; let y: Int }

    var context: GraphicsContext
    let size: CGSize
    let pixel: Bool
    let face: Face
    let look: CGSize
    let blink: Bool
    let hovered: Bool
    let working: Bool
    let time: Double
    let macTones: (Color, Color, Color)
    let skin: Skin

    private var palette = Palette(edge: Color(red:0.19,green:0.23,blue:0.28), shade: .gray,
                                  base: .white, light: .white, shine: .white,
                                  blush: .pink, accent: .blue, accentShade: .blue, eye: .black)
    private var grid: [Cell: Int] = [:]
    private var colors: [Color] = []
    private var pixelOffsetX = 0
    private var pixelOffsetY = 0
    private var baseY: CGFloat { size.height / 2 - 1 }
    private var centerX: CGFloat { size.width / 4 }
    private var eyeX: CGFloat { max(-2, min(2, look.width / 2)) }
    private var eyeY: CGFloat { max(-1, min(1, look.height / 2)) }
    private var bob: CGFloat { working ? CGFloat(sin(time * 4.0) * 0.65) : 0 }

    mutating func draw() {
        context.scaleBy(x: 2, y: 2) // One board cell is exactly two screen points.
        if skin == .elements {
            drawElements()
        } else {
            palette = paletteFor(skin)
            switch skin {
            case .football: drawFootball()
            case .cat: drawCat()
            case .wizard: drawWizard()
            case .onigiri: drawOnigiri()
            case .cactus: drawCactus()
            case .astronaut: drawAstronaut()
            case .basket: drawBasket()
            case .elements, .classic: break
            }
        }
        if pixel { flushPixels() }
    }

    private func paletteFor(_ skin: Skin) -> Palette {
        switch skin {
        case .football:
            return Palette(edge: Color(red:0.36,green:0.30,blue:0.25), shade: Color(red:0.72,green:0.69,blue:0.60), base: Color(red:0.91,green:0.89,blue:0.80), light: Color(red:0.98,green:0.96,blue:0.88), shine: .white, blush: Color(red:0.96,green:0.58,blue:0.56), accent: Color(red:0.35,green:0.61,blue:0.74), accentShade: Color(red:0.24,green:0.43,blue:0.57), eye: Color(red:0.16,green:0.21,blue:0.25))
        case .cat:
            return Palette(edge: Color(red:0.40,green:0.25,blue:0.19), shade: Color(red:0.60,green:0.38,blue:0.24), base: Color(red:0.79,green:0.53,blue:0.32), light: Color(red:0.92,green:0.68,blue:0.43), shine: Color(red:1.0,green:0.84,blue:0.61), blush: Color(red:0.95,green:0.55,blue:0.57), accent: Color(red:0.75,green:0.53,blue:0.38), accentShade: Color(red:0.49,green:0.32,blue:0.25), eye: Color(red:0.20,green:0.22,blue:0.20))
        case .wizard:
            return Palette(edge: Color(red:0.27,green:0.29,blue:0.46), shade: Color(red:0.47,green:0.49,blue:0.67), base: Color(red:0.70,green:0.72,blue:0.84), light: Color(red:0.84,green:0.85,blue:0.92), shine: Color(red:0.96,green:0.94,blue:0.89), blush: Color(red:0.92,green:0.56,blue:0.61), accent: Color(red:0.48,green:0.46,blue:0.70), accentShade: Color(red:0.30,green:0.30,blue:0.49), eye: Color(red:0.19,green:0.20,blue:0.33))
        case .onigiri:
            return Palette(edge: Color(red:0.41,green:0.40,blue:0.35), shade: Color(red:0.77,green:0.74,blue:0.66), base: Color(red:0.93,green:0.91,blue:0.83), light: Color(red:0.99,green:0.98,blue:0.92), shine: .white, blush: Color(red:0.95,green:0.57,blue:0.59), accent: Color(red:0.27,green:0.38,blue:0.31), accentShade: Color(red:0.16,green:0.25,blue:0.22), eye: Color(red:0.19,green:0.22,blue:0.21))
        case .cactus:
            return Palette(edge: Color(red:0.25,green:0.39,blue:0.30), shade: Color(red:0.31,green:0.52,blue:0.38), base: Color(red:0.45,green:0.68,blue:0.48), light: Color(red:0.63,green:0.79,blue:0.55), shine: Color(red:0.79,green:0.88,blue:0.63), blush: Color(red:0.96,green:0.59,blue:0.62), accent: Color(red:0.83,green:0.48,blue:0.53), accentShade: Color(red:0.63,green:0.33,blue:0.42), eye: Color(red:0.17,green:0.26,blue:0.21))
        case .astronaut:
            return Palette(edge: Color(red:0.34,green:0.42,blue:0.52), shade: Color(red:0.64,green:0.73,blue:0.81), base: Color(red:0.88,green:0.91,blue:0.91), light: Color(red:0.96,green:0.97,blue:0.94), shine: .white, blush: Color(red:0.96,green:0.57,blue:0.62), accent: Color(red:0.35,green:0.64,blue:0.82), accentShade: Color(red:0.24,green:0.44,blue:0.64), eye: Color(red:0.13,green:0.27,blue:0.37))
        case .basket:
            return Palette(edge: Color(red:0.40,green:0.23,blue:0.19), shade: Color(red:0.67,green:0.34,blue:0.20), base: Color(red:0.88,green:0.48,blue:0.26), light: Color(red:0.97,green:0.63,blue:0.33), shine: Color(red:1.0,green:0.77,blue:0.47), blush: Color(red:0.97,green:0.54,blue:0.54), accent: Color(red:0.40,green:0.59,blue:0.76), accentShade: Color(red:0.25,green:0.40,blue:0.59), eye: Color(red:0.22,green:0.20,blue:0.19))
        default:
            return Palette(edge: .black, shade: .gray, base: .white, light: .white, shine: .white, blush: .pink, accent: .blue, accentShade: .blue, eye: .black)
        }
    }

    // MARK: - Primitive drawing

    private func point(_ x: CGFloat, _ y: CGFloat) -> CGPoint {
        CGPoint(x: centerX + x, y: baseY + y)
    }

    private mutating func register(_ c: Color) -> Int {
        if let n = colors.firstIndex(of: c) { return n }
        colors.append(c)
        return colors.count - 1
    }

    private mutating func cell(_ x: Int, _ y: Int, _ color: Color) {
        grid[Cell(x: x + pixelOffsetX, y: y + pixelOffsetY)] = register(color)
    }

    private mutating func pixelRect(_ x: Int, _ y: Int, _ w: Int, _ h: Int, _ color: Color) {
        guard w > 0, h > 0 else { return }
        for yy in y..<y+h { for xx in x..<x+w { cell(xx, yy, color) } }
    }

    private func isInsideEllipse(_ x: CGFloat, _ y: CGFloat, _ rx: CGFloat, _ ry: CGFloat) -> Bool {
        guard rx > 0, ry > 0 else { return false }
        return x*x/(rx*rx) + y*y/(ry*ry) <= 1
    }

    private mutating func ellipse(_ x: CGFloat, _ y: CGFloat, _ rx: CGFloat, _ ry: CGFloat, _ color: Color) {
        ellipse(x,y,rx,ry,edge:color,shade:color,base:color,light:color,shine:color)
    }

    private mutating func ellipse(_ x: CGFloat, _ y: CGFloat, _ rx: CGFloat, _ ry: CGFloat,
                                  edge: Color? = nil, shade: Color? = nil, base: Color? = nil,
                                  light: Color? = nil, shine: Color? = nil) {
        let edgeColor = edge ?? palette.edge
        let shadeColor = shade ?? palette.shade
        let baseColor = base ?? palette.base
        let lightColor = light ?? palette.light
        let shineColor = shine ?? palette.shine
        if pixel {
            let x0 = Int(floor(x-rx-1)), x1 = Int(ceil(x+rx+1))
            let y0 = Int(floor(y-ry-1)), y1 = Int(ceil(y+ry+1))
            for yy in y0...y1 { for xx in x0...x1 {
                let dx = CGFloat(xx) + 0.5 - x, dy = CGFloat(yy) + 0.5 - y
                if isInsideEllipse(dx,dy,rx,ry) {
                    let edgeDist = max(abs(dx)/rx,abs(dy)/ry)
                    let col: Color
                    if edgeDist > 0.79 { col = edgeColor }
                    else if dy > ry*0.42 { col = shadeColor }
                    else if dx < -rx*0.25 && dy < -ry*0.05 { col = lightColor }
                    else { col = baseColor }
                    cell(xx,yy,col)
                }
            }}
            // A short, sharp glint, always snapped to the 2 point grid.
            pixelRect(Int(x-rx*0.52),Int(y-ry*0.58),max(1,Int(rx*0.28)),1,shineColor)
        } else {
            let r = CGRect(x: point(x-rx,y-ry).x, y: point(x-rx,y-ry).y, width: rx*2, height: ry*2)
            let path = Path(ellipseIn:r)
            context.fill(path, with:.linearGradient(Gradient(colors:[lightColor,baseColor,shadeColor]),startPoint:point(x-rx,y-ry),endPoint:point(x+rx,y+ry)))
            context.stroke(path, with:.color(edgeColor), lineWidth:0.85)
            let highlight = Path(ellipseIn:CGRect(x:point(x-rx*0.58,y-ry*0.62).x,y:point(x-rx*0.58,y-ry*0.62).y,width:rx*0.65,height:max(1,ry*0.22)))
            context.fill(highlight, with:.color(shineColor.opacity(0.82)))
        }
    }

    private func inside(_ x: CGFloat, _ y: CGFloat, _ points: [(CGFloat,CGFloat)]) -> Bool {
        guard points.count > 2 else { return false }
        var hit = false
        var j = points.count-1
        for i in points.indices {
            let (xi,yi)=points[i], (xj,yj)=points[j]
            if ((yi > y) != (yj > y)) && x < (xj-xi)*(y-yi)/(yj-yi)+xi { hit.toggle() }
            j=i
        }
        return hit
    }

    private mutating func polygon(_ points: [(CGFloat,CGFloat)], color: Color,
                                  edge: Color? = nil, shade: Color? = nil) {
        guard points.count > 2 else { return }
        let xs=points.map{$0.0}, ys=points.map{$0.1}
        let x0=Int(floor(xs.min() ?? 0)), x1=Int(ceil(xs.max() ?? 0))
        let y0=Int(floor(ys.min() ?? 0)), y1=Int(ceil(ys.max() ?? 0))
        if pixel {
            for y in y0...y1 { for x in x0...x1 where inside(CGFloat(x)+0.5,CGFloat(y)+0.5,points) {
                let border = !inside(CGFloat(x)+1.55,CGFloat(y)+0.5,points) || !inside(CGFloat(x)-0.55,CGFloat(y)+0.5,points) || !inside(CGFloat(x)+0.5,CGFloat(y)+1.55,points) || !inside(CGFloat(x)+0.5,CGFloat(y)-0.55,points)
                cell(x,y,border ? (edge ?? palette.edge) : (y > y0+(y1-y0)*2/3 ? (shade ?? palette.shade) : color))
            }}
        } else {
            var path=Path(); path.move(to:point(points[0].0,points[0].1))
            for p in points.dropFirst(){path.addLine(to:point(p.0,p.1))}; path.closeSubpath()
            context.fill(path,with:.linearGradient(Gradient(colors:[palette.light,color,shade ?? palette.shade]),startPoint:point(xs.min() ?? 0,ys.min() ?? 0),endPoint:point(xs.max() ?? 0,ys.max() ?? 0)))
            context.stroke(path,with:.color(edge ?? palette.edge),lineWidth:0.85)
        }
    }

    private mutating func stroke(_ pts: [(CGFloat,CGFloat)], color: Color, width: CGFloat = 1.2) {
        guard pts.count > 1 else { return }
        if pixel {
            for pair in zip(pts,pts.dropFirst()) {
                let (a,b)=pair
                let dx=b.0-a.0, dy=b.1-a.1
                let steps=max(Int(abs(dx)),Int(abs(dy)),1)
                for i in 0...steps {
                    let q=CGFloat(i)/CGFloat(steps)
                    let x=Int((a.0+dx*q).rounded()), y=Int((a.1+dy*q).rounded())
                    pixelRect(x,y,max(1,Int(width.rounded())),max(1,Int(width.rounded())),color)
                }
            }
        } else {
            var path=Path(); path.move(to:point(pts[0].0,pts[0].1))
            for p in pts.dropFirst(){path.addLine(to:point(p.0,p.1))}
            context.stroke(path,with:.color(color),style:StrokeStyle(lineWidth:width, lineCap:.round,lineJoin:.round))
        }
    }

    private mutating func roundRect(_ x: CGFloat,_ y: CGFloat,_ w: CGFloat,_ h: CGFloat,
                                    _ radius: CGFloat,_ color: Color, edge: Color? = nil) {
        if pixel { pixelRect(Int(x.rounded()),Int(y.rounded()),Int(w.rounded()),Int(h.rounded()),color) }
        else {
            let origin=point(x,y)
            let path=Path(roundedRect:CGRect(x:origin.x,y:origin.y,width:w,height:h),cornerRadius:radius)
            context.fill(path,with:.linearGradient(Gradient(colors:[palette.light,color,palette.shade]),startPoint:point(x,y),endPoint:point(x+w,y+h)))
            if let edge { context.stroke(path,with:.color(edge),lineWidth:0.8) }
        }
    }

    private mutating func faceAt(_ x: CGFloat,_ y: CGFloat, spacing: CGFloat = 5,
                                 eye: Color? = nil, cheek: Color? = nil) {
        let ink=eye ?? palette.eye, blush=cheek ?? palette.blush
        if face == .sleeping || (face == .normal && blink) {
            stroke([(x-spacing/2-1,y),(x-spacing/2,y+0.9),(x-spacing/2+1,y)],color:ink,width:0.8)
            stroke([(x+spacing/2-1,y),(x+spacing/2,y+0.9),(x+spacing/2+1,y)],color:ink,width:0.8)
        } else if face == .happy {
            stroke([(x-spacing/2-1,y+0.5),(x-spacing/2,y-0.7),(x-spacing/2+1,y+0.5)],color:ink,width:0.8)
            stroke([(x+spacing/2-1,y+0.5),(x+spacing/2,y-0.7),(x+spacing/2+1,y+0.5)],color:ink,width:0.8)
        } else {
            let eyeY=y+(face == .surprised ? -0.5 : 0)+eyeY
            let erx: CGFloat = face == .surprised ? 1.35 : 1.0
            let ery: CGFloat = face == .surprised ? 1.8 : 1.55
            for ex in [x-spacing/2+eyeX,x+spacing/2+eyeX] {
                ellipse(ex,eyeY,erx+0.45,ery+0.45,edge:ink,shade:ink,base:ink,light:ink,shine:ink)
                ellipse(ex-0.12,eyeY+0.05,erx*0.58,ery*0.68,edge:Color(red:0.22,green:0.39,blue:0.49),shade:Color(red:0.25,green:0.46,blue:0.57),base:Color(red:0.37,green:0.63,blue:0.71),light:Color(red:0.63,green:0.82,blue:0.84),shine:.white)
                if !pixel { ellipse(ex-0.38,eyeY-0.48,0.28,0.32,base:.white,light:.white,shine:.white) }
                else { pixelRect(Int((ex-0.5).rounded()),Int((eyeY-0.9).rounded()),1,1,.white) }
            }
        }
        ellipse(x-spacing/2-1.6,y+2.1,1.05,0.65,base:blush,light:blush,shine:blush)
        ellipse(x+spacing/2+0.6,y+2.1,1.05,0.65,base:blush,light:blush,shine:blush)
        switch face {
        case .surprised:
            ellipse(x,y+3.0,0.85,1.15,edge:palette.edge,shade:palette.accentShade,base:palette.accent,light:palette.light,shine:palette.light)
        case .working:
            stroke([(x-0.9,y+3.1),(x,y+3.6),(x+0.9,y+3.1)],color:palette.edge,width:0.7)
        case .happy:
            ellipse(x,y+3.2,1.15,0.72,edge:palette.edge,shade:palette.accentShade,base:palette.accent,light:palette.accent,shine:palette.accent)
        case .sleeping:
            stroke([(x-0.8,y+3.0),(x,y+3.45),(x+0.8,y+3.0)],color:palette.edge,width:0.65)
        case .normal:
            stroke([(x-0.8,y+3.1),(x,y+3.45),(x+0.8,y+3.1)],color:palette.edge,width:0.65)
        }
    }

    private mutating func arm(_ side: CGFloat,_ y: CGFloat,_ color: Color,_ raised: Bool = false) {
        let wave=raised ? CGFloat(sin(time*6)*0.75) : 0
        let endY=raised ? y-5+wave : y+3
        stroke([(side*7,y),(side*10,y+1),(side*11,endY)],color:palette.edge,width:2.5)
        stroke([(side*7,y),(side*10,y+1),(side*11,endY)],color:color,width:1.5)
        ellipse(side*11,endY,1.6,1.5,edge:palette.edge,shade:color,base:color,light:palette.light,shine:palette.shine)
    }

    private mutating func feet(_ width: CGFloat = 5, _ color: Color? = nil) {
        let c=color ?? palette.accentShade
        stroke([(-3,-4),(-3,-1)],color:palette.edge,width:2)
        stroke([(3,-4),(3,-1)],color:palette.edge,width:2)
        ellipse(-4,-0.5,2.4,1.1,edge:palette.edge,shade:c,base:c,light:palette.light,shine:palette.light)
        ellipse(4,-0.5,2.4,1.1,edge:palette.edge,shade:c,base:c,light:palette.light,shine:palette.light)
    }

    private mutating func ground(_ width: CGFloat) {
        if pixel {
            pixelRect(Int(-width/2),-1,Int(width),1,Color.black.opacity(0.10))
        } else {
            let r=CGRect(x:point(-width/2,-0.7).x,y:point(-width/2,-0.7).y,width:width,height:1.4)
            context.fill(Path(ellipseIn:r),with:.color(Color.black.opacity(0.12)))
        }
    }

    private mutating func flushPixels() {
        var paths: [Int: Path] = [:]
        for (c,i) in grid {
            var path=paths[i] ?? Path()
            path.addRect(CGRect(x:centerX+CGFloat(c.x),y:baseY+CGFloat(c.y),width:1,height:1))
            paths[i]=path
        }
        for (i,path) in paths { context.fill(path,with:.color(colors[i])) }
    }

    // MARK: - Theme artwork

    private mutating func drawFootball() {
        ground(20)
        let float = working ? abs(sin(time*5))*4 : 0
        // Stubby uniform, shorts and limbs.
        arm(-1,-12,palette.accentShade)
        arm(1,-12,palette.accentShade,hovered && !working)
        roundRect(-7,-12,14,9,3,palette.accent,edge:palette.edge)
        roundRect(-6,-5,12,4,1.8,palette.accentShade,edge:palette.edge)
        feet(5,palette.accentShade)
        // Big stitched ball head.
        ellipse(0,-24+bob,13,11.5)
        polygon([(-2,-31),(-5,-28),(-4,-25),(-1,-24),(2,-26),(1,-29)],color:palette.shade,edge:palette.edge)
        stroke([(-12,-25),(-8,-27),(-6,-29)],color:palette.shade,width:0.7)
        stroke([(12,-25),(8,-27),(6,-29)],color:palette.shade,width:0.7)
        faceAt(0,-23+bob,spacing:6)
        if working { miniBall(15,-17-float,4.0) }
        else { roundRect(-5,-14,10,2,1,palette.light) }
    }

    private mutating func miniBall(_ x: CGFloat,_ y: CGFloat,_ r: CGFloat) {
        ellipse(x,y,r,r,edge:palette.edge,shade:palette.shade,base:palette.base,light:palette.light,shine:palette.shine)
        polygon([(x-1,y-2),(x+1,y-1),(x+1,y+1),(x-1,y+2),(x-2,y)],color:palette.accentShade,edge:palette.accentShade)
    }

    private mutating func drawCat() {
        ground(20)
        // tail and tiny body
        stroke([(9,-5),(12,-4),(13,-7),(12,-10),(10,-10)],color:palette.edge,width:2.2)
        stroke([(9,-5),(12,-4),(13,-7),(12,-10),(10,-10)],color:palette.accent,width:1.2)
        arm(-1,-11,palette.accentShade)
        arm(1,-11,palette.accentShade,hovered && !working)
        ellipse(0,-8,7.2,6.1,edge:palette.edge,shade:palette.shade,base:palette.base,light:palette.light,shine:palette.light)
        stroke([(-3,-4),(-3,-1)],color:palette.edge,width:2); stroke([(3,-4),(3,-1)],color:palette.edge,width:2)
        ellipse(-4,-0.5,2.2,1,palette.accentShade); ellipse(4,-0.5,2.2,1,palette.accentShade)
        // ears behind the broad, caramel face
        polygon([(-12,-30),(-12,-38),(-5,-33),(0,-34),(6,-39),(12,-31),(12,-21),(-12,-21)],color:palette.base,edge:palette.edge,shade:palette.shade)
        polygon([(-10,-31),(-10,-36),(-6,-33)],color:palette.blush,edge:palette.blush)
        polygon([(7,-33),(11,-36),(10,-30)],color:palette.blush,edge:palette.blush)
        ellipse(0,-27+bob,12.5,10.5,edge:palette.edge,shade:palette.shade,base:palette.base,light:palette.light,shine:palette.shine)
        stroke([(-8,-27),(-6,-25)],color:palette.accentShade,width:0.8)
        stroke([(8,-27),(6,-25)],color:palette.accentShade,width:0.8)
        faceAt(0,-26+bob,spacing:5.5)
        stroke([(-9,-25),(-13,-24)],color:palette.light,width:0.55); stroke([(9,-25),(13,-24)],color:palette.light,width:0.55)
        if working { laptop() }
    }

    private mutating func drawWizard() {
        ground(20)
        arm(-1,-11,palette.accentShade)
        arm(1,-11,palette.accentShade,hovered && !working)
        // Mantle, little shoes and clasp.
        polygon([(-8,-13),(-7,-20),(0,-22),(7,-20),(8,-13),(5,-4),(-5,-4)],color:palette.accent,edge:palette.edge,shade:palette.accentShade)
        stroke([(-3,-4),(-3,-1)],color:palette.edge,width:2); stroke([(3,-4),(3,-1)],color:palette.edge,width:2)
        ellipse(-4,-0.5,2.2,1,palette.accentShade); ellipse(4,-0.5,2.2,1,palette.accentShade)
        ellipse(0,-22+bob,10,8.5,edge:palette.edge,shade:palette.shade,base:palette.light,light:palette.shine,shine:palette.shine)
        faceAt(0,-22+bob,spacing:4.7)
        // Tall floppy cap and brim are the defining silhouette.
        polygon([(-12,-29),(-9,-32),(-5,-34),(-1,-47),(2,-43),(10,-35),(13,-31),(11,-29)],color:palette.accent,edge:palette.edge,shade:palette.accentShade)
        stroke([(-11,-30),(-4,-31),(4,-31),(12,-30)],color:palette.edge,width:2.5)
        stroke([(-10,-29),(-4,-29),(4,-29),(11,-29)],color:palette.accentShade,width:1.3)
        polygon([(-1,-39),(0,-37),(2,-37),(1,-35),(2,-33),(0,-34),(-2,-33),(-2,-36),(-4,-37),(-1,-38)],color:palette.shine,edge:palette.shine)
        if working { cauldron() }
        else { stroke([(8,-15),(12,-21),(14,-25)],color:palette.shine,width:1.4) }
    }

    private mutating func cauldron() {
        let sway = working ? sin(time*4)*0.7 : 0
        roundRect(-8+sway,-15,16,7,2.5,Color(red:0.30,green:0.34,blue:0.42),edge:palette.edge)
        ellipse(0+sway,-15,8,2.2,base:Color(red:0.52,green:0.61,blue:0.63),light:Color(red:0.68,green:0.75,blue:0.74),shine:palette.shine)
        stroke([(-5+sway,-8),(-6+sway,-5)],color:palette.edge,width:1.4); stroke([(5+sway,-8),(6+sway,-5)],color:palette.edge,width:1.4)
        let bubbleY = -18 - CGFloat(abs(sin(time*3))*2)
        ellipse(10+sway,bubbleY,1.1,1.1,base:palette.shine,light:palette.shine,shine:palette.shine)
        stroke([(7,-14),(10,-12),(12,-15)],color:palette.shine,width:1.0)
    }

    private mutating func drawOnigiri() {
        ground(19)
        arm(-1,-11,palette.accentShade)
        arm(1,-11,palette.accentShade,hovered && !working)
        // Soft triangular rice head, like a small wrapped snack.
        polygon([(-13,-13),(-12,-23),(-9,-30),(-3,-37),(0,-39),(3,-37),(9,-30),(12,-23),(13,-13),(9,-8),(-9,-8)],color:palette.base,edge:palette.edge,shade:palette.shade)
        polygon([(-10,-27),(-6,-33),(-2,-37),(1,-37),(6,-30)],color:palette.shine,edge:palette.shine)
        // Nori is a wide little bib, leaving the face clear.
        roundRect(-9,-16,18,8,2,palette.accentShade,edge:palette.edge)
        pixelRect(-5,-14,1,1,palette.light); pixelRect(4,-13,1,1,palette.light)
        faceAt(0,-24,spacing:5.2)
        stroke([(-3,-7),(-3,-2)],color:palette.edge,width:2); stroke([(3,-7),(3,-2)],color:palette.edge,width:2)
        ellipse(-4,-1,2.2,1,palette.accentShade); ellipse(4,-1,2.2,1,palette.accentShade)
        if working { laptop() }
    }

    private mutating func laptop() {
        let (top,bottom,base)=macTones
        roundRect(-11,-18,22,10,1.2,top,edge:palette.edge)
        roundRect(-11,-13,22,5,0,bottom)
        roundRect(-13,-8,26,2,0.8,base,edge:palette.edge)
        if pixel { applePixelMark() }
    }

    private mutating func applePixelMark() {
        // Même marque discrète que le Mac de Pom : un petit trait clair au centre du capot.
        pixelRect(0,-15,1,2,Color.white.opacity(0.85))
    }

    private mutating func drawCactus() {
        ground(18)
        // Pot, upright arms and broad, rounded body.
        roundRect(-9,-7,18,5,1.5,Color(red:0.69,green:0.39,blue:0.31),edge:Color(red:0.42,green:0.25,blue:0.23))
        stroke([(-3,-4),(-3,-1)],color:palette.edge,width:2); stroke([(3,-4),(3,-1)],color:palette.edge,width:2)
        ellipse(-4,-0.5,2.2,1,Color(red:0.39,green:0.31,blue:0.27)); ellipse(4,-0.5,2.2,1,Color(red:0.39,green:0.31,blue:0.27))
        // Little arms are cactus branches; all limbs remain chunky.
        stroke([(-5,-14),(-10,-14),(-10,-21),(-8,-22)],color:palette.edge,width:3)
        stroke([(-5,-14),(-10,-14),(-10,-21),(-8,-22)],color:palette.base,width:1.7)
        stroke([(5,-14),(10,-14),(10,-20),(8,-21)],color:palette.edge,width:3)
        stroke([(5,-14),(10,-14),(10,-20),(8,-21)],color:palette.base,width:1.7)
        ellipse(0,-19+bob,7.7,14,edge:palette.edge,shade:palette.shade,base:palette.base,light:palette.light,shine:palette.shine)
        for yy in [-27,-22,-17,-12] { stroke([(-4,CGFloat(yy)),(-3.4,CGFloat(yy)+1)],color:palette.shine,width:0.6); stroke([(4,CGFloat(yy)),(3.4,CGFloat(yy)+1)],color:palette.shine,width:0.6) }
        faceAt(0,-19+bob,spacing:3.3)
        // Flower opens as six separate petals while coding.
        let open=working ? 1 + abs(sin(time*3))*1.6 : 1
        ellipse(0,-35,1.4,2.1*open,edge:palette.accentShade,shade:palette.accentShade,base:palette.accent,light:palette.light,shine:palette.light)
        ellipse(-2.2,-34,1.8*open,1.7,edge:palette.accentShade,shade:palette.accent,base:palette.accent,light:palette.light,shine:palette.light)
        ellipse(2.2,-34,1.8*open,1.7,edge:palette.accentShade,shade:palette.accent,base:palette.accent,light:palette.light,shine:palette.light)
        ellipse(0,-34,1,1,palette.shine)
    }

    private mutating func drawAstronaut() {
        ground(21)
        context.translateBy(x:0,y:working ? CGFloat(sin(time*2.2)*1.5) : 0)
        arm(-1,-12,palette.accentShade)
        arm(1,-12,palette.accentShade,hovered && !working)
        roundRect(-8,-14,16,12,3,palette.base,edge:palette.edge)
        roundRect(-6,-12,12,6,1.5,palette.accent,edge:palette.accentShade)
        ellipse(0,-9,1.1,1.1,base:palette.shine,light:palette.shine,shine:palette.shine)
        stroke([(-3,-3),(-3,-1)],color:palette.edge,width:2); stroke([(3,-3),(3,-1)],color:palette.edge,width:2)
        ellipse(-4,-0.5,2.2,1,palette.accentShade); ellipse(4,-0.5,2.2,1,palette.accentShade)
        // Large glass helmet, readable blue rim and face.
        ellipse(0,-26+bob,14,12.5,edge:palette.edge,shade:palette.shade,base:palette.base,light:palette.light,shine:palette.shine)
        ellipse(0,-26+bob,11,9,edge:palette.accentShade,shade:Color(red:0.22,green:0.48,blue:0.65),base:Color(red:0.38,green:0.68,blue:0.82),light:Color(red:0.63,green:0.83,blue:0.89),shine:.white)
        stroke([(-7,-31+bob),(-4,-34+bob),(-1,-35+bob)],color:.white.opacity(0.8),width:1.0)
        faceAt(0,-25+bob,spacing:5,eye:Color(red:0.10,green:0.25,blue:0.33))
        // antenna tip blinks warmly; no glow.
        stroke([(0,-38+bob),(0,-42+bob)],color:palette.edge,width:1)
        ellipse(0,-43+bob,1.7,1.7,edge:palette.edge,shade:palette.accent,base:(working && Int(time*5).isMultiple(of:2)) ? palette.shine : palette.accent,light:palette.shine,shine:palette.shine)
        context.translateBy(x:0,y:working ? -CGFloat(sin(time*2.2)*1.5) : 0)
    }

    private mutating func drawBasket() {
        ground(21)
        arm(-1,-12,palette.accentShade)
        arm(1,-12,palette.accentShade,hovered && !working)
        // Tiny jersey with a stitched number.
        polygon([(-8,-15),(-7,-20),(-4,-22),(0,-21),(4,-22),(7,-20),(8,-15),(6,-5),(-6,-5)],color:palette.accent,edge:palette.edge,shade:palette.accentShade)
        stroke([(-3,-4),(-3,-1)],color:palette.edge,width:2); stroke([(3,-4),(3,-1)],color:palette.edge,width:2)
        ellipse(-4,-0.5,2.3,1.1,palette.accentShade); ellipse(4,-0.5,2.3,1.1,palette.accentShade)
        stroke([(-1,-16),(-1,-12),(1,-12),(1,-16)],color:palette.shine,width:0.75)
        ellipse(0,-25+bob,13,11.2,edge:palette.edge,shade:palette.shade,base:palette.base,light:palette.light,shine:palette.shine)
        stroke([(0,-36+bob),(0,-14+bob)],color:palette.edge,width:0.8)
        stroke([(-12,-25+bob),(12,-25+bob)],color:palette.edge,width:0.8)
        stroke([(-8,-33+bob),(-5,-29+bob),(-4,-25+bob),(-5,-21+bob),(-8,-17+bob)],color:palette.edge,width:0.65)
        stroke([(8,-33+bob),(5,-29+bob),(4,-25+bob),(5,-21+bob),(8,-17+bob)],color:palette.edge,width:0.65)
        faceAt(0,-25+bob,spacing:5.5)
        if working { miniBall(15,-4-abs(sin(time*5))*7,4.1) }
    }

    private mutating func drawElements() {
        let original=palette
        let elements: [(CGFloat,Palette)] = [
            (-25, Palette(edge:Color(red:0.52,green:0.25,blue:0.21),shade:Color(red:0.82,green:0.34,blue:0.20),base:Color(red:0.96,green:0.49,blue:0.24),light:Color(red:1,green:0.69,blue:0.32),shine:Color(red:1,green:0.84,blue:0.49),blush:Color(red:0.98,green:0.55,blue:0.56),accent:Color(red:0.97,green:0.67,blue:0.33),accentShade:Color(red:0.66,green:0.35,blue:0.23),eye:Color(red:0.28,green:0.17,blue:0.17))),
            (-8, Palette(edge:Color(red:0.21,green:0.44,blue:0.60),shade:Color(red:0.24,green:0.55,blue:0.75),base:Color(red:0.28,green:0.68,blue:0.88),light:Color(red:0.47,green:0.82,blue:0.94),shine:Color(red:0.81,green:0.94,blue:0.98),blush:Color(red:0.98,green:0.56,blue:0.61),accent:Color(red:0.36,green:0.68,blue:0.85),accentShade:Color(red:0.20,green:0.45,blue:0.64),eye:Color(red:0.13,green:0.28,blue:0.37))),
            (8, Palette(edge:Color(red:0.39,green:0.32,blue:0.27),shade:Color(red:0.52,green:0.43,blue:0.35),base:Color(red:0.68,green:0.57,blue:0.44),light:Color(red:0.81,green:0.70,blue:0.54),shine:Color(red:0.91,green:0.81,blue:0.64),blush:Color(red:0.96,green:0.57,blue:0.58),accent:Color(red:0.48,green:0.58,blue:0.43),accentShade:Color(red:0.31,green:0.41,blue:0.34),eye:Color(red:0.20,green:0.21,blue:0.19))),
            (25, Palette(edge:Color(red:0.42,green:0.47,blue:0.52),shade:Color(red:0.67,green:0.74,blue:0.77),base:Color(red:0.86,green:0.89,blue:0.87),light:Color(red:0.94,green:0.96,blue:0.92),shine:.white,blush:Color(red:0.97,green:0.58,blue:0.63),accent:Color(red:0.60,green:0.72,blue:0.80),accentShade:Color(red:0.41,green:0.53,blue:0.65),eye:Color(red:0.20,green:0.24,blue:0.28)))
        ]
        for (i,(x,p)) in elements.enumerated() {
            palette=p
            let hop: CGFloat = working ? abs(sin(time*4-Double(i)*0.65))*1.6 : 0
            context.translateBy(x:x,y:-hop)
            pixelOffsetX = Int(x.rounded())
            pixelOffsetY = Int((-hop).rounded())
            if i == 0 { // flame
                polygon([(-6,-5),(-7,-11),(-4,-15),(-4,-19),(-1,-17),(1,-22),(4,-17),(6,-14),(7,-7),(4,-4)],color:p.base,edge:p.edge,shade:p.shade)
                polygon([(-3,-9),(-2,-14),(0,-12),(2,-16),(4,-11),(3,-7)],color:p.light,edge:p.light)
                ellipse(0,-23,1.2,2.0,base:p.accent,light:p.shine,shine:p.shine)
            } else if i == 1 { // droplet
                polygon([(-7,-5),(-7,-11),(-4,-16),(0,-23),(4,-16),(7,-11),(7,-5),(4,-3),(-4,-3)],color:p.base,edge:p.edge,shade:p.shade)
                stroke([(-3,-16),(-2,-18)],color:p.shine,width:0.8)
            } else if i == 2 { // pebble
                ellipse(0,-12,7.2,8.2,edge:p.edge,shade:p.shade,base:p.base,light:p.light,shine:p.shine)
                polygon([(-4,-15),(-1,-19),(2,-17),(1,-14)],color:p.light,edge:p.light)
            } else { // breeze
                polygon([(-7,-5),(-7,-12),(-3,-16),(-7,-19),(-3,-22),(0,-18),(4,-21),(6,-16),(4,-13),(7,-10),(5,-5)],color:p.base,edge:p.edge,shade:p.shade)
                stroke([(-3,-16),(0,-16)],color:p.shine,width:0.8)
            }
            // shared compact torso, rounded arms and feet
            ellipse(0,-5,4.4,3.8,edge:p.edge,shade:p.shade,base:p.light,light:p.shine,shine:p.shine)
            let wave = hovered && i == 3 && !working ? CGFloat(sin(time*6)*0.7) : 0
            stroke([(-3,-6),(-6,-5),(-7,-8-wave)],color:p.edge,width:1.7)
            stroke([(3,-6),(6,-5),(7,-5)],color:p.edge,width:1.7)
            stroke([(-1,-2),(-1,0)],color:p.edge,width:1.4); stroke([(1,-2),(1,0)],color:p.edge,width:1.4)
            ellipse(-2,-0.3,1.5,0.7,p.accentShade); ellipse(2,-0.3,1.5,0.7,p.accentShade)
            faceAt(0,-12,spacing:2.8,eye:p.eye,cheek:p.blush)
            context.translateBy(x:-x,y:hop)
            pixelOffsetX = 0
            pixelOffsetY = 0
        }
        palette=original
        ground(68)
    }
}
