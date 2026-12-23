import SwiftUI

/// A box from above, with everything in it. Shown whole, a tap only comes closer, because 81 spots
/// on a small phone are too small for gloves. Close up, a tap counts.
struct BoxGrid<Trail: View>: View {
    let location: Location
    /// Where to look first.
    var mark: Well?
    var tapped: ((Well) -> Void)?
    /// Something was dragged to a spot.
    var dropped: ((UUID, Well) -> Void)?
    /// Where the box is, on the line above it.
    @ViewBuilder let trail: Trail

    @Environment(LocationBook.self) private var book
    @Environment(ItemKeeper<Stock>.self) private var shelf
    @Environment(LabThings.self) private var lab
    @State private var isWhole = true
    @State private var focus: Well?
    @State private var target: Well?

    var body: some View {
        if let grid = location.grid {
            let filled = book.filled(in: location.id)
            VStack(alignment: .leading, spacing: 4) {
                // Above the box and not in it, so it covers no spot.
                HStack(spacing: 8) {
                    trail.padding(.vertical, 4).frame(maxWidth: .infinity, alignment: .leading)
                    zoom
                }
                WellGrid(shape: grid, focus: focus ?? mark, isWhole: isWhole) { well, size in
                    spot(well, holding: filled[well], size)
                }
                .simultaneousGesture(
                    MagnifyGesture().onEnded { pinch in
                        if pinch.magnification > 1.15 { isWhole = false }
                        if pinch.magnification < 0.85 { isWhole = true }
                    }
                )
                .background(Look.card, in: SketchBox())
                .clipShape(SketchBox())
                .overlay { SketchBox().stroke(Look.ink, lineWidth: Look.line).allowsHitTesting(false) }
            }
            .onChange(of: mark) { _, new in focus = new }
        }
    }

    private var zoom: some View {
        Button { isWhole.toggle() } label: {
            Image(systemName: isWhole ? "plus.magnifyingglass" : "minus.magnifyingglass")
                .font(.title3.bold())
                .frame(width: 48, height: 44)
                .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        // VoiceOver reaches every spot at any size.
        .accessibilityHidden(true)
    }

    @ViewBuilder private func spot(_ well: Well, holding thing: UUID?, _ size: CGFloat) -> some View {
        let name = thing.map { PlacedThings(shelf: shelf, lab: lab).name($0) }
        let cap = SpotCap(spot: well.name, name: name, size: size, isMarked: well == mark, isTarget: well == target)
            .onTapGesture {
                focus = well
                if size < 44 { isWhole = false } else { tapped?(well) }
            }
            .accessibilityElement(children: .ignore)
            .accessibilityLabel(LocationText().spot(well, holding: name))
            .accessibilityAddTraits(tapped == nil ? [] : .isButton)
            .accessibilityAddTraits(well == mark ? .isSelected : [])
            .accessibilityAction { tapped?(well) }
        if let dropped {
            let landing = cap.dropDestination(for: String.self) { words, _ in
                // Text dragged in from another app is not one of these.
                guard let id = words.first.flatMap(UUID.init(uuidString:)), book.place(of: id) != nil else { return false }
                dropped(id, well)
                return true
            } isTargeted: { isOver in
                if isOver { target = well } else if target == well { target = nil }
            }
            if let thing {
                landing.draggable(thing.uuidString) {
                    SpotCap(spot: well.name, name: name, size: 72).frame(width: 72, height: 72)
                }
            } else {
                landing
            }
        } else {
            cap
        }
    }
}
