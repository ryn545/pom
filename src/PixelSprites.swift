import SwiftUI

enum PixelArt {
    static func classic(_ color: PomColor) -> Sprite {
        let t = color.tones
        let cloud = color == .cloud
        return Sprite(rows: [
        ".........wwwwwwwwwwwwww.........",
        "......wwwWWWWWWWWWWWWWWwww......",
        ".....wWWWWWWWWWWWWWWWWWWWWw.....",
        "....wWhhWWWWWWWWWWWWWWWWWWWw....",
        "...wWhhWWWWWWWWWWWWWWWWWWWWWw...",
        "...wWhWWWWWWWWWWWWWWWWWWWWWWw...",
        "..wWWWWWWWWWWWWWWWWWWWWWWWWWWw..",
        "..wWWWWWWWWWWWWWWWWWWWWWWWWWWw..",
        "..wWWWWWWWWWWWWWWWWWWWWWWWWWWw..",
        "..wWWWWWWWWWWWWWWWWWWWWWWWWWWw..",
        "..wWWWWWWWWWWWWWWWWWWWWWWWWWWw..",
        "..wWWWWWWWWWWWWWWWWWWWWWWWWWWw..",
        "..wWWWWWWWWWWWWWWWWWWWWWWWWWWw..",
        "..wWWWWWWWWWWWWWWWWWWWWWWWWWWw..",
        "bbwWWWWWWWWWWWWWWWWWWWWWWWWWWwbb",
        "bbbWWWWWWWWWWWWWWWWWWWWWWWWWWbbb",
        "bbbWWWWWWWWWWWWWWWWWWWWWWWWWWbbb",
        "bbwWWWWWWWWWWWWWWWWWWWWWWWWWWwbb",
        "..wWWWWWWWWWWWWWWWWWWWWWWWWWWw..",
        "..wWWWWWWWWWWWWWWWWWWWWWWWWWWw..",
        "...wWWWWWWWWWWWWWWWWWWWWWWWWw...",
        "...wWWWWWWWWWWWWWWWWWWWWWWWWw...",
        "....wWWWWWWWWWWWWWWWWWWWWWWw....",
        ".....wWWWWWWWWWWWWWWWWWWWWw.....",
        "......wwwWWWWWWWWWWWWWWwww......",
        ".........wwwwwwwwwwwwww.........",
        ".........bbbb......bbbb.........",
        ".........bbbb......bbbb.........",
        ], colors: [
            "w": cloud ? Color(red: 0.77, green: 0.80, blue: 0.86) : t.edge,
            "W": cloud ? Color(red: 0.98, green: 0.98, blue: 0.96) : t.shade,
            "h": cloud ? Color.white : t.light,
            "b": cloud ? Color(red: 0.72, green: 0.75, blue: 0.81) : t.feet,
        ])
    }
    static let classicFace = PixelFace(left: (9, 9), right: (21, 9), mouth: (14, 15), color: Color(white: 0.15))

    static let football = Sprite(rows: [
        "...........wwwwwwwwwwww...........", "........wwwwWWWWWWWWWWwwww........",
        ".....wwwwWWWWWWWWWWWWWWWWwwww.....", "...wwwWWWWWWWWWWWWWWWWWWWWWWwww...",
        "..wwWWWWWWWWWWWWWWWWWWWWWWWWWWww..", ".wwWWWWWWWWWWWWWWWWWWWWWWWWWWWWWWw",
        "wWWWWWWWWWWWWWWWWWWWWWWWWWWWWWWWWw", "WWWWWWWWWWWWWWWWWWWWWWWWWWWWWWWWWW",
        "WWWWWWWWWWWWWWWWWWWWWWWWWWWWWWWWWW", "WWWWWWWWWWWWWWWWWWWWWWWWWWWWWWWWWW",
        "WWWWWWWWWWWWWWWWWWWWWWWWWWWWWWWWWW", "WWWWWWWWWWWWWWWWWWWWWWWWWWWWWWWWWW",
        "wWWWWWWWWWWWWWWWWWWWWWWWWWWWWWWWWw", "wwWWWWWWWWWWWWWWWWWWWWWWWWWWWWWWww",
        ".wwBBBBBBBBBBBBBBBBBBBBBBBBBBBBww.", ".wbBBBBBBBBBBBBBBBBBBBBBBBBBBBBbw.",
        "..bBBBBBBBBBBBBBBBBBBBBBBBBBBBBb..", "..bBBWWBBWWBBBBBBBBBBBBBBBBBBBBb..",
        "..bBBWWBBWWBBBBBBBBBBBBBBBBBBBBb..", "..bBBBBBBBBBBBBBBBBBBBBBBBBBBBBb..",
        "..bBWWWWWWWWWWWWWWWWWWWWWWWWWWBb..", "..bBWWBBWWBBWWWWWWWWWWWWWWWWWWBb..",
        "..bBWWBBWWBBWWWWWWWWWWWWWWWWWWBb..", "..bBWWBBWWBBWWWWWWWWWWWWWWWWWWBb..",
        "..bBWWBBWWBBWWWWWWWWWWWWWWWWWWBb..", "..bBBBBBBBBBBBBBBBBBBBBBBBBBBBBb..",
        "...bbbbbbbbbbbbbbbbbbbbbbbbbbbb...", ".......bbbbb......bbbbb...........",
        ".......bbbbb......bbbbb...........",
    ], colors: [
        "w": Color(red: 0.72, green: 0.75, blue: 0.81), "W": Color(red: 0.98, green: 0.98, blue: 0.96),
        "b": Color(red: 0.71, green: 0.75, blue: 0.82), "B": Color(red: 0.37, green: 0.53, blue: 0.78),
    ])
    static let footballFace = PixelFace(left: (10, 7), right: (22, 7), mouth: (15, 12), color: Color(white: 0.15))
    static let soccerBall = Sprite(rows: ["...wwww...", ".wwwwwwww.", "wwwwwwwwww", "wwwwddddww", "wwwwddddww", "wwwwddddww", "wwwwwwwwww", ".wwwwwwww.", "...wwww..."], colors: ["w": Color(red: 0.96, green: 0.96, blue: 0.93), "d": Color(red: 0.39, green: 0.43, blue: 0.49)])

    static let cat = Sprite(rows: [
        "..oo..pppp..oo........oo..pppp..oo..", "..oorrpppprroo........oorrpppprroo..",
        "..oorrrppprroo........oorrrppprroo..", "...orrpppproo..........orrpppproo...",
        "....oooooooo............oooooooo....", "....oOOOOOOOooooooooooooOOOOOOOo....",
        "...ooOOOOOOOOOOOOOOOOOOOOOOOOOOoo...", "..ooOOOOOOOOOOOOOOOOOOOOOOOOOOOOoo..",
        ".ooOOOOOOOOOOOOOOOOOOOOOOOOOOOOOOoo.", "ooOOOOOOOOOOOOOOOOOOOOOOOOOOOOOOOOoo",
        "oOOOOOOOOOOOOOOOOOOOOOOOOOOOOOOOOOOo", "OOOOOOOOOOOOOOOOOOOOOOOOOOOOOOOOOOOO",
        "OOOOOOOOOOOOOOOOOOOOOOOOOOOOOOOOOOOO", "OOOOOOOOOOOOOOOOOOOOOOOOOOOOOOOOOOOO",
        "OOOOOOOOOOOOOOOOOOOOOOOOOOOOOOOOOOOO", "OOOOOOOOOOOOOOOOOOOOOOOOOOOOOOOOOOOO",
        "oOOOOOOOOOOOOOOOOOOOOOOOOOOOOOOOOOOo", "ooOOOOOOOOOOOOOOOOOOOOOOOOOOOOOOOOoo",
        ".ooOOOOOOOOOOOOOOOOOOOOOOOOOOOOOOoo.", "..ooOOOOOOOOOOOOOOOOOOOOOOOOOOOOoo..",
        "...ooOOOOOOOOOOOOOOOOOOOOOOOOoo.....", "....oooOOOOOOOOOOOOOOOOOOOOooo......",
        ".......ooooOOOOOOOOOOOOoooo.........", "........bbOOOObbbbOOOObb............",
        "........bbOOOObbbbOOOObb............",
    ], colors: ["o": Color(red: 0.66, green: 0.40, blue: 0.25), "O": Color(red: 0.92, green: 0.66, blue: 0.43), "r": Color(red: 0.94, green: 0.57, blue: 0.61), "p": Color(red: 0.98, green: 0.75, blue: 0.76), "b": Color(red: 0.77, green: 0.48, blue: 0.31)])
    static let catFace = PixelFace(left: (10, 11), right: (24, 11), mouth: (16, 16), color: Color(white: 0.15))
    static let catTail = Sprite(rows: ["......oo", ".....oo.", "....oo..", "...oo...", "..oo....", ".oo.....", "oo......", "o.......", "oo......", ".oo.....", "..oo....", "...oo...", "....oo..", ".....oo."], colors: ["o": Color(red: 0.66, green: 0.40, blue: 0.25)])

    static let wizard = Sprite(rows: [
        ".................nn.................", "................nNNn................", "...............nNNNNn...............", "..............nNNNNNNn..............",
        ".............nNNNNNNNNn.............", "............nNNNNNNNNNNn............", "...........nNNNNNNNNNNNNn...........", "..........nNNNNNNNNNNNNNNn..........",
        ".........nNNNNNNNNNNNNNNNNn.........", "........nNNNNNNNNNNNNNNNNNNn........", ".......nNNNNNNNNNNNNNNNNNNNNn.......", "......nNNNNNNNNNNNNNNNNNNNNNNn......",
        ".....nNNNNNNNNNNNNNNNNNNNNNNNNn.....", "....nNNNNNNNNNNNNNNNNNNNNNNNNNNn....", "...nNNNNNNNNNNNNNNNNNNNNNNNNNNNNn...", "..nnnnnnnnnnnnnnnnnnnnnnnnnnnnnnnn..",
        ".............yy.....................", "............yyyy....................", ".............yy.....................", "..............y.....................",
        "........ll................ll........", ".....llllll..............llllll.....", "....llvvvvvvvvvvvvvvvvvvvvvvvvll....", "..llvvvvvvvvvvvvvvvvvvvvvvvvvvvvll..",
        ".lvVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVvl.", "lvVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVvl", "vVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVv", "VVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVV",
        "VVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVV", "VVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVV", "VVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVV", "VVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVV",
        "VVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVV", "VVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVV", "vVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVv", "lvVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVvl",
        ".lvVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVvl.", "..lvVVVVVVVVVVVVVVVVVVVVVVVVVVVVvl..", "....llVVVVVVVVVVVVVVVVVVVVVVVVll....", "......llllllllllllllllllllllll......",
        "..........vvVVVVVVVVVVVVvv..........", "..........vvVVVVVVVVVVVVvv..........",
    ], colors: ["n": Color(red: 0.20, green: 0.27, blue: 0.46), "N": Color(red: 0.28, green: 0.36, blue: 0.57), "y": Color(red: 0.90, green: 0.70, blue: 0.36), "l": Color(red: 0.48, green: 0.42, blue: 0.67), "v": Color(red: 0.56, green: 0.50, blue: 0.73), "V": Color(red: 0.78, green: 0.73, blue: 0.88)])
    static let wizardFace = PixelFace(left: (10, 26), right: (24, 26), mouth: (16, 31), color: Color(white: 0.15))
    static let cauldron = Sprite(rows: ["....gggggggggggg....", "..ggGGGGGGGGGGGGgg..", ".ggGGGGGGGGGGGGGGgg.", "ggggggppppppgggggggg", "ggGGGGPPPPPPGGGGGGgg", ".ggGGGGGGGGGGGGGGgg.", "..ggGGGGGGGGGGGGgg..", "...gggggggggggggg...", "....gggggggggggg....", ".....dd......dd.....", "......dddddddd......", ".......dddddd......."], colors: ["g": Color(red: 0.22, green: 0.27, blue: 0.31), "G": Color(red: 0.34, green: 0.41, blue: 0.46), "d": Color(red: 0.27, green: 0.32, blue: 0.37), "p": Color(red: 0.52, green: 0.74, blue: 0.60), "P": Color(red: 0.68, green: 0.84, blue: 0.66)])

    static let onigiri = Sprite(rows: [
        "................ww................", "...............wWWw...............", "..............wWWWWw..............", ".............wWWWWWWw.............", "............wWWWWWWWWw............", "...........wWWWWWWWWWWw...........",
        "..........wWWWWWWWWWWWWw..........", ".........wWWWWWWWWWWWWWWw.........", "........wWWWWWWWWWWWWWWWWw........", ".......wWWWWWWWWWWWWWWWWWWw.......", "......wWWWWWWWWWWWWWWWWWWWWw......", ".....wWWWWWWWWWWWWWWWWWWWWWWw.....",
        "....wWWWWWWWWWWWWWWWWWWWWWWWWw....", "...wWWWWWWWWWWWWWWWWWWWWWWWWWWw...", "..wWWWWWWWWWWWWWWWWWWWWWWWWWWWWw..", ".wWWWWWWWWWWWWWWWWWWWWWWWWWWWWWWw.",
        ".wWWWWWWWWWWWWWWWWWWWWWWWWWWWWWWw.", ".wWWWWWWWWWWWWWWWWWWWWWWWWWWWWWWw.", "..wWWWWWWWWWWWWWWWWWWWWWWWWWWWWw..", "...wWWWWWWWWWWWWWWWWWWWWWWWWWWw...",
        "....wWWWWWWWWWWWWWWWWWWWWWWWWw....", ".....wWWWWWWWWWWWWWWWWWWWWWWw.....", "......ggggggggggggggggggggg.......", "......ggGGGGGGGGGGGGGGGGGgg.......",
        ".......ggGGGGGGGGGGGGGGGgg........", "........ggggggggggggggggg.........",
    ], colors: ["w": Color(red: 0.73, green: 0.76, blue: 0.81), "W": Color(red: 0.99, green: 0.98, blue: 0.94), "g": Color(red: 0.16, green: 0.24, blue: 0.21), "G": Color(red: 0.22, green: 0.31, blue: 0.26)])
    static let onigiriFace = PixelFace(left: (10, 12), right: (22, 12), mouth: (14, 17), color: Color(white: 0.15))

    static let cactus = Sprite(rows: [
        "..............gggggg..............", ".............gGGGGGGg.............", ".............gGGGGGGg.............", ".............gGGGGGGg.............", ".............gGGGGGGg.............",
        ".............gGGGGGGg.............", ".....gggg....gGGGGGGg....gggg.....", "....gGGGGg...gGGGGGGg...gGGGGg....", "....gGGGGgggggGGGGGGgggggGGGGg....", ".....gggggGGGGGGGGGGGGGGggggg.....",
        ".........gGGGGGGGGGGGGGGg.........", ".........gGGGGGGGGGGGGGGg.........", ".........gGGGGGGGGGGGGGGg.........", ".........gGGGGGGGGGGGGGGg.........",
        ".........gGGGGGGGGGGGGGGg.........", ".........gGGGGGGGGGGGGGGg.........", ".........gGGGGGGGGGGGGGGg.........", ".........gGGGGGGGGGGGGGGg.........",
        ".........gGGGGGGGGGGGGGGg.........", ".........gGGGGGGGGGGGGGGg.........", ".........gGGGGGGGGGGGGGGg.........", ".........gGGGGGGGGGGGGGGg.........",
        ".........gGGGGGGGGGGGGGGg.........", "..........ggGGGGGGGGGGgg..........", "...........gggggggggggg...........", ".......dddddddddddddddd...........",
        ".......dDDDDDDDDDDDDDDDDd.........", ".......dDDDDDDDDDDDDDDDDd.........", ".......dDDDDDDDDDDDDDDDDd.........", "........dDDDDDDDDDDDDDDd..........",
        "........dddddddddddddddd..........",
    ], colors: ["g": Color(red: 0.34, green: 0.49, blue: 0.39), "G": Color(red: 0.56, green: 0.69, blue: 0.53), "d": Color(red: 0.57, green: 0.34, blue: 0.27), "D": Color(red: 0.76, green: 0.48, blue: 0.37)])
    static let cactusFace = PixelFace(left: (12, 14), right: (19, 14), mouth: (15, 18), color: Color(white: 0.15))
    static let cactusFlower = Sprite(rows: ["..ppp..", "ppppppp", "ppppppp", "ppypppp", "pyyyppp", "ppypppp", "ppppppp", "..ppp.."], colors: ["p": Color(red: 0.88, green: 0.53, blue: 0.62), "y": Color(red: 0.94, green: 0.75, blue: 0.40)])

    static let astronaut = Sprite(rows: [
        "...............gggggg...............", "............gggWWWWWWggg............", "..........ggWWWWWWWWWWWWgg..........", "........ggWWWWWWWWWWWWWWWWgg........",
        ".......gWWWWWWWWWWWWWWWWWWWWg.......", "......gWWWWWWWWWWWWWWWWWWWWWWg......", ".....gWWWWWWWWWWWWWWWWWWWWWWWWg.....", "....gWWWWWWWWWWWWWWWWWWWWWWWWWWg....",
        "...gWWWWWWWWWWWWWWWWWWWWWWWWWWWWg...", "..gWWWWWWWWWWWWWWWWWWWWWWWWWWWWWWg..", ".gWWWWWWWWWWWWWWWWWWWWWWWWWWWWWWWWg.", "gWWWWWWWWWWWWWWWWWWWWWWWWWWWWWWWWWWg",
        "gWWWWWWWWWWWWWWWWWWWWWWWWWWWWWWWWWWg", "gWWWWWWWWWWWWWWWWWWWWWWWWWWWWWWWWWWg", "gWWWWWWWWWWWWWWWWWWWWWWWWWWWWWWWWWWg", "gWWWWWWWWWWWWWWWWWWWWWWWWWWWWWWWWWWg",
        "gWWWWWWWWWWWWWWWWWWWWWWWWWWWWWWWWWWg", "gWWWWWWWWWWWWWWWWWWWWWWWWWWWWWWWWWWg", "gWWWWWWWWWWWWWWWWWWWWWWWWWWWWWWWWWWg", "gWWWWWWWWWWWWWWWWWWWWWWWWWWWWWWWWWWg",
        "gWWWWWWWWWWWWWWWWWWWWWWWWWWWWWWWWWWg", "gWWWWWWWWWWWWWWWWWWWWWWWWWWWWWWWWWWg", "gWWWWWWWWWWWWWWWWWWWWWWWWWWWWWWWWWWg", "gWWWWWWWWWWWWWWWWWWWWWWWWWWWWWWWWWWg",
        "gWWWWWWWWWWWWWWWWWWWWWWWWWWWWWWWWWWg", "gWWWWWWWWWWWWWWWWWWWWWWWWWWWWWWWWWWg", "gWWWWWWWWWWWWWWWWWWWWWWWWWWWWWWWWWWg", "gWWWWWWWWWWWWWWWWWWWWWWWWWWWWWWWWWWg",
        "..ggWWWWWWWWWWWWWWWWWWWWWWWWWWWWgg..", "...gggWWWWWWWWWWWWWWWWWWWWWWWWggg...", ".....gggggggWWWWWWWWWWWWWWggggg.....",
        ".......gggggggggggggggggggg.........", ".......gggggggggggggggggggggg.......",
        "..........bbggggggggggggbb..........", "..........bbggggggggggggbb..........", ".........gggggggggggggggggg.........",
    ], colors: ["g": Color(red: 0.63, green: 0.69, blue: 0.78), "W": Color(red: 0.97, green: 0.98, blue: 0.99), "b": Color(red: 0.46, green: 0.62, blue: 0.80)])
    static let astronautFace = PixelFace(left: (11, 12), right: (23, 12), mouth: (16, 17), color: Color(red: 0.76, green: 0.88, blue: 0.97))

    static let basket = Sprite(rows: [
        "................rrrr................",
        ".............RRRRRRRRRR.............",
        "..........RRRRRRRRRRRRRRRR..........",
        "........RRRRRRRRRRRRRRRRRRRR........",
        ".......RRRRRRRRRRRRRRRRRRRRRR.......",
        "......RRRRRRRRRRRRRRRRRRRRRRRR......",
        ".....BBBBBBBBBBBBBBBBBBBBBBBBBB.....",
        ".....bBJJJJJJJJJJJJJJJJJJJJJJBb.....",
        ".....bBJJJJJJJJJJJJJJJJJJJJJJBb.....",
        ".....bBJJJJJJJJJJJJJJJJJJJJJJBb.....",
        "..bbbbBJJJJJJJJJJJJJJJJJJJJJJBbbbb..",
        "..bbbbBJJJJJJJJJJJJJJJJJJJJJJBbbbb..",
        "..bbbbBJJJJJJJJJJJJJJJJJJJJJJBbbbb..",
        "..bbbbBJJJJJJJJJJJJJJJJJJJJJJBbbbb..",
        "..bbbbBJJJJJJJJJJJJJJJJJJJJJJBbbbb..",
        ".....bBJJJJJJJNNNJNNNJJJJJJJJBb.....",
        ".....bBJJJJJJJNJNJNJNJJJJJJJJBb.....",
        ".....bBJJJJJJJNJNJNJNJJJJJJJJBb.....",
        ".....bBJJJJJJJNJNJNJNJJJJJJJJBb.....",
        ".......BBBBBBBBBBBBBBBBBBBBBB.......",
        "...........bb..........bb...........",
        "...........bb..........bb..........."
    ], colors: ["r": Color(red: 0.64, green: 0.29, blue: 0.33), "R": Color(red: 0.87, green: 0.45, blue: 0.48), "b": Color(red: 0.25, green: 0.35, blue: 0.53), "B": Color(red: 0.38, green: 0.52, blue: 0.71), "J": Color(red: 0.36, green: 0.49, blue: 0.67), "N": Color(red: 0.98, green: 0.98, blue: 0.94)])
    static let basketFace = PixelFace(left: (7, 9), right: (17, 9), mouth: (11, 14), color: Color(white: 0.15))
    static let basketball = Sprite(rows: ["....ooo....", "..ooooooo..", ".ooooooooo.", "oooodddoooo", "oodoooooodo", "oodoooooodo", "oodoooooodo", "oooodddoooo", ".ooooooooo.", "..ooooooo..", "....ooo...."], colors: ["o": Color(red: 0.84, green: 0.47, blue: 0.29), "d": Color(red: 0.42, green: 0.29, blue: 0.25)])

    static let laptop = Sprite(rows: [
        "....SSSSSSSSSSSSSSSS....", "..SSSSSSSSSSSSSSSSSSSS..", ".sSSSSSSSSSSSSSSSSSSSSs.", ".sSSSSSSSSSSSSSSSSSSSSs.", ".sSSSSSSSSSSSSSSSSSSSSs.", ".sSSSSSSSSSSSSSSSSSSSSs.", ".sSSSSSSSSSSSSSSSSSSSSs.", ".sSSSSSSSSShSSSSSSSSSSs.", ".sSSSSSSSSShSSSSSSSSSSs.", ".sSSSSSSSSSSSSSSSSSSSSs.", ".sSSSSSSSSSSSSSSSSSSSSs.", "..ssssssssssssssssssss..", "bbbbbbbbbbbbbbbbbbbbbbbb", ".bbbbbbbbbbbbbbbbbbbbbb.", "...bbbbbbbbbbbbbbbb....."
    ], colors: ["S": Color(white: 0.56), "s": Color(white: 0.36), "b": Color(white: 0.43), "h": Color(white: 0.88)])

    static let fire = Sprite(rows: ["......rrr......", ".....rRRRr.....", "....rRRRRRr....", "..rrrRRRRRRrr..", ".rRRRRRRRRRRRr.", "rRRRRRRRRRRRRRr", "rRRRRRRRRRRRRRr", "rRRRRRRRRRRRRRr", ".rRRRRRRRRRRRr.", "..rRRRRRRRRRr..", "...rRRRRRRRr...", "....rRRRRRr....", ".....rRRRr.....", "......rrr......", ".......gg......", "......gggg.....", "....gggggg.....", "....gggggg....."], colors: ["r": Color(red: 0.67, green: 0.36, blue: 0.32), "R": Color(red: 0.91, green: 0.55, blue: 0.39), "g": Color(red: 0.98, green: 0.76, blue: 0.51)])
    static let water = Sprite(rows: [".......bb......", "......bBBb.....", "......bBBb.....", ".....bBBBBb....", ".....bBBBBb....", "....bBBBBBBb...", "....bBBBBBBb...", "...bBBBBBBBBb..", "...bBBBBBBBBb..", "..bBBBBBBBBBBb.", ".bBBhBBBBBBBBb.", ".bBBhBBBBBBBBb.", "..bBBBBBBBBBBb.", "...bBBBBBBBBb..", "...bBBBBBBBBb..", "....bBBBBBBb...", ".....bbbbbb....", ".......bb......"], colors: ["b": Color(red: 0.34, green: 0.53, blue: 0.70), "B": Color(red: 0.57, green: 0.73, blue: 0.83), "h": Color(red: 0.82, green: 0.90, blue: 0.92)])
    static let earth = Sprite(rows: ["......ggg......", ".....gGGGg.....", "......ggg......", ".......g.......", "......gGGg.....", ".....gGGGGg....", "...rrrKKKKKrrr.", "..rKKKKKKKKKKKr", ".rKKKKKKKKKKKKK", "KKKKKKKKKKKKKKK", "KKKKKKKKKKKKKKK", "KKKKKKKKKKKKKKK", "rKKKKKKKKKKKKKr", ".rKKKKKKKKKKKr.", "..rrKKKKKKKrr..", ".....rrrrrrr...", "......rrrrr....", ".......rrr....."], colors: ["g": Color(red: 0.31, green: 0.48, blue: 0.36), "G": Color(red: 0.54, green: 0.68, blue: 0.47), "r": Color(red: 0.46, green: 0.38, blue: 0.32), "K": Color(red: 0.67, green: 0.57, blue: 0.46)])
    static let air = Sprite(rows: [".......cc......", ".....ccCCcc....", "....cCCCCCCc...", "...cCCCCCCCCc..", "..cCCCCCCCCCCc.", ".cCCCCCCCCCCCCc", "cCCCCCCCCCCCCCC", "cCCCCCCCCCCCCCC", "cCCCCCCCCCCCCCC", "cCCCCCCCCCCCCCC", ".cCCCCCCCCCCCCc", "..cCCCCCCCCCCc.", "....cCCCCCCc...", ".....ssssss....", ".....ssss......", "......ss.......", ".....ssss......", "....ssssss....."], colors: ["c": Color(red: 0.62, green: 0.69, blue: 0.77), "C": Color(red: 0.94, green: 0.95, blue: 0.93), "s": Color(red: 0.81, green: 0.85, blue: 0.87)])
    static let smallFace = PixelFace(left: (3, 7), right: (9, 7), mouth: (6, 12), color: Color(white: 0.15))
}
