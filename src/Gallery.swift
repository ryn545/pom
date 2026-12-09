import Cocoa
import SwiftUI

// MARK: - Galerie : tous les personnages côte à côte

@MainActor
final class GalleryModel: ObservableObject {
    /// Un état d'humeur par personnage, pour les animer chacun dans sa case.
    let moods: [Skin: Mood]
    @Published var selected: Skin
    var onPick: ((Skin) -> Void)?
    var onStyle: ((Skin, Look) -> Void)?
    var onPomColor: ((PomColor) -> Void)?

    init(current: Mood) {
        selected = current.skin
        var m: [Skin: Mood] = [:]
        for skin in Skin.allCases {
            let mood = Mood()
            mood.skin = skin
            mood.styles = current.styles
            mood.macColor = current.macColor
            mood.pomColor = current.pomColor
            m[skin] = mood
        }
        moods = m
    }

    /// Recopie le style et la couleur du Mac quand ils changent ailleurs.
    func sync(from current: Mood) {
        selected = current.skin
        for mood in moods.values {
            mood.styles = current.styles
            mood.macColor = current.macColor
            mood.pomColor = current.pomColor
        }
    }
}

struct GalleryView: View {
    @ObservedObject var model: GalleryModel

    private let columns = Array(repeating: GridItem(.fixed(178), spacing: 14), count: 3)

    var body: some View {
        VStack(alignment: .leading, spacing: 18) {
            VStack(alignment: .leading, spacing: 4) {
                Text("Choisir un personnage")
                    .font(.system(size: 22, weight: .bold, design: .rounded))
                Text("Clique sur un personnage pour l'adopter. Le petit sélecteur change son style.")
                    .font(.system(size: 12))
                    .foregroundStyle(.secondary)
            }
            LazyVGrid(columns: columns, spacing: 14) {
                ForEach(Skin.allCases, id: \.self) { skin in
                    if let mood = model.moods[skin] {
                        GalleryCard(mood: mood, selected: model.selected == skin,
                                    pick: { model.selected = skin; model.onPick?(skin) },
                                    setStyle: { look in model.onStyle?(skin, look) },
                                    setPomColor: { color in model.onPomColor?(color) })
                    }
                }
            }
        }
        .padding(.horizontal, 24)
        .padding(.top, 34)
        .padding(.bottom, 24)
        .background(.regularMaterial)
    }
}

struct GalleryCard: View {
    @ObservedObject var mood: Mood
    var selected: Bool
    var pick: () -> Void
    var setStyle: (Look) -> Void
    var setPomColor: (PomColor) -> Void = { _ in }
    @State private var hover = false

    /// Petites pastilles pour changer la couleur de Pom.
    private var pomSwatches: some View {
        HStack(spacing: 6) {
            ForEach(PomColor.allCases, id: \.self) { color in
                Circle()
                    .fill(color.tones.shade)
                    .frame(width: 12, height: 12)
                    .overlay(Circle().strokeBorder(Color.primary.opacity(0.15), lineWidth: 0.5))
                    .padding(2)
                    .overlay(Circle().strokeBorder(Color.accentColor, lineWidth: mood.pomColor == color ? 1.5 : 0))
                    .contentShape(Circle())
                    .onTapGesture { setPomColor(color) }
                    .help(color.name)
            }
        }
    }

    var body: some View {
        VStack(spacing: 8) {
            ZStack {
                CharacterView(mood: mood, zFloat: false)
                    .scaleEffect(mood.skin == .elements ? 0.85 : 1)
            }
            .frame(width: 178, height: 112)
            .clipped()
            .overlay(alignment: .top) {
                if mood.skin == .classic { pomSwatches.padding(.top, 2) }
            }

            VStack(spacing: 2) {
                Text(mood.skin.nickname)
                    .font(.system(size: 14, weight: .bold, design: .rounded))
                    .lineLimit(1)
                    .minimumScaleFactor(0.55)
                    .padding(.horizontal, 10)
                Text(mood.skin.name)
                    .font(.system(size: 11))
                    .foregroundStyle(.secondary)
            }

            Picker("", selection: Binding(get: { mood.style }, set: { setStyle($0) })) {
                ForEach(Look.allCases, id: \.self) { Text($0.name).tag($0) }
            }
            .pickerStyle(.segmented)
            .labelsHidden()
            .controlSize(.small)
            .frame(width: 150)
        }
        .padding(.vertical, 12)
        .frame(width: 178)
        .background(
            RoundedRectangle(cornerRadius: 16, style: .continuous)
                .fill(Color.primary.opacity(hover || selected ? 0.07 : 0.035))
        )
        .overlay(
            RoundedRectangle(cornerRadius: 16, style: .continuous)
                .strokeBorder(selected ? Color.accentColor : Color.primary.opacity(0.08), lineWidth: selected ? 2 : 0.5)
        )
        .contentShape(RoundedRectangle(cornerRadius: 16, style: .continuous))
        .onTapGesture(perform: pick)
        .onHover { h in
            hover = h
            mood.hovered = h
            mood.face = h ? .happy : .normal
        }
        .animation(.easeOut(duration: 0.18), value: hover)
        .animation(.easeOut(duration: 0.18), value: selected)
    }
}
