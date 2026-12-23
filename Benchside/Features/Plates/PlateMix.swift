import SwiftUI

/// On a plate whose wells are all given out: make the master mix for it, or open the one it has.
struct PlateMixButton: View {
    let map: PlateMap
    let open: (UUID) -> Void
    @Environment(ItemKeeper<MixSheet>.self) private var mixes

    var body: some View {
        if let wells = map.reactions {
            VStack(alignment: .leading, spacing: 8) {
                if let mix = mixes.items.latest(for: map.id) {
                    Button { open(mix.id) } label: { words("plate.mix.open") }.buttonStyle(InkButtonStyle())
                    MixWellsNote(mix: mix, plate: map)
                } else {
                    make(mixes.items.toCopy())
                    Text(SessionText().count("plate.mix.count", wells)).font(.footnote).foregroundStyle(Look.faintInk)
                }
            }
        }
    }

    /// Asks where the reagents come from only if there are any to take over.
    @ViewBuilder private func make(_ earlier: [MixSheet]) -> some View {
        if earlier.isEmpty {
            Button { make(like: nil) } label: { words("plate.mix.make") }.buttonStyle(InkButtonStyle())
        } else {
            Menu {
                Button(Copy.text("plate.mix.new"), systemImage: "plus") { make(like: nil) }
                ForEach(earlier) { mix in
                    Button(Copy.text("plate.mix.like", mix.title), systemImage: "doc.on.doc") { make(like: mix) }
                }
            } label: {
                words("plate.mix.make")
            }
            .menuStyle(.button)
            .buttonStyle(InkButtonStyle())
        }
    }

    private func words(_ key: String) -> some View { Text(Copy.text(key)).frame(maxWidth: .infinity) }

    private func make(like earlier: MixSheet?) {
        guard let mix = MixSheet(for: map, like: earlier) else { return }
        mixes.put(mix)
        open(mix.id)
    }
}

/// Under the volume while it is empty: what the plate's own mix comes to in each well.
struct PlateMixVolume: View {
    let map: PlateMap
    let use: (Volume) -> Void
    @Environment(ItemKeeper<MixSheet>.self) private var mixes

    var body: some View {
        if map.marks.isEmpty, let mix = mixes.items.latest(for: map.id), case .done(let plan) = mix.outcome(), let volume = plan.perWell {
            Button { use(volume) } label: {
                Text(Copy.text("plate.mix.volume", PlateText().volume(volume)))
                    .font(.system(.subheadline, design: .rounded, weight: .semibold))
                    .foregroundStyle(Look.accent)
                    .frame(minHeight: 44)
                    .contentShape(Rectangle())
            }
            .buttonStyle(.plain)
            .accessibilityLabel(Copy.text("plate.mix.volume", PlateText().volume(volume, spoken: true)))
        }
    }
}
