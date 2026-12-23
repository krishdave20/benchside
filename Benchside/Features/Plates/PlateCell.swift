import SwiftUI

/// One well from above. The number or name says which sample it is, and a tick says it is filled, so
/// the color is only decoration.
struct PlateCell: View {
    enum State { case off, waiting, next, isIn }

    let well: Well
    /// The sample's number and name. Nil on a plate without samples, and for a well left empty.
    let sample: (number: Int, name: String)?
    let state: State
    let size: CGFloat

    private static let colors = [
        Look.liquid, Look.agar, Look.blush, Look.pair(0xB9DE9C, 0x4F7F4A), Look.pair(0xCDB9EE, 0x6F5C9A), Look.pair(0xF7C6DC, 0x94607A),
    ]

    static func color(_ number: Int) -> Color { colors[(number - 1 + colors.count) % colors.count] }

    var body: some View {
        let isLarge = size >= 44
        ZStack {
            WobblyCircle().fill(fill)
            WobblyCircle().stroke(state == .next ? Look.accent : Look.ink.opacity(state == .off ? 0.25 : 1), lineWidth: line)
            VStack(spacing: -1) {
                if state == .isIn { Image(systemName: "checkmark").font(.system(size: size * (isLarge ? 0.24 : 0.5), weight: .heavy)) }
                if isLarge || state != .isIn {
                    ForEach(Array(words(isLarge).enumerated()), id: \.offset) { Text($1) }
                        .font(.system(size: max(size * (isLarge ? 0.22 : 0.42), 7), weight: .bold, design: .rounded))
                        .foregroundStyle(state == .off ? Look.faintInk : Look.ink)
                }
            }
            .padding(.horizontal, isLarge ? size * 0.1 : 0)
        }
        .lineLimit(1)
        .minimumScaleFactor(0.6)
        .contentShape(Rectangle())
    }

    private func words(_ isLarge: Bool) -> [String] {
        guard let sample else { return isLarge ? [well.name] : [] }
        return isLarge ? CapName.lines(sample.name) : [String(sample.number)]
    }

    private var fill: Color {
        if let sample { return Self.color(sample.number).opacity(state == .waiting ? 0.45 : 1) }
        return state == .isIn ? Look.liquid : state == .next ? Look.highlighter : Look.card
    }

    private var line: CGFloat { (state == .next ? 4.5 : state == .off ? 1.5 : 2.5) * (size < 44 ? 0.7 : 1) }
}

/// The plate with everything on it. Shown whole, a tap on a small well only comes closer, so a glove
/// cannot hit the wrong one.
struct PlateGrid: View {
    let map: PlateMap
    /// False while painting, when nothing is next.
    var showsProgress = true
    var focus: Well?
    @Binding var isWhole: Bool
    var tapped: ((Well) -> Void)?

    @State private var near: Well?

    var body: some View {
        // Worked out once here, and not again for each of 384 wells.
        let filled = map.filled
        let planned = Set(map.plan)
        let next = showsProgress ? map.next : nil
        let numbers = Dictionary(uniqueKeysWithValues: map.samples.enumerated().map { ($1.id, (number: $0 + 1, name: $1.name)) })
        WellGrid(shape: map.shape, focus: near ?? focus, isWhole: isWhole) { well, size in
            let sample = map.painted[well].flatMap { numbers[$0] }
            let isPlanned = showsProgress ? planned.contains(well) : sample != nil
            let state: PlateCell.State = filled.contains(well) ? .isIn : well == next ? .next : isPlanned ? .waiting : .off
            PlateCell(well: well, sample: sample, state: state, size: size)
                .onTapGesture {
                    if size < 44 { (near, isWhole) = (well, false) } else { tapped?(well) }
                }
                .accessibilityElement(children: .ignore)
                .accessibilityLabel([well.name, sample?.name].compactMap(\.self).joined(separator: ", "))
                .accessibilityValue(words(state))
                .accessibilityAddTraits(tapped == nil ? [] : .isButton)
                .accessibilityAction { tapped?(well) }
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
        // After a tap the grid follows the next well again.
        .onChange(of: focus) { near = nil }
    }

    private func words(_ state: PlateCell.State) -> String {
        switch state {
        case .off: Copy.text("plate.well.off")
        case .waiting: showsProgress ? Copy.text("plate.well.waiting") : ""
        case .next: Copy.text("plate.well.next")
        case .isIn: Copy.text("plate.well.in")
        }
    }
}

/// Goes between the whole plate and a close look.
struct PlateZoom: View {
    @Binding var isWhole: Bool

    var body: some View {
        Button { isWhole.toggle() } label: {
            Image(systemName: isWhole ? "plus.magnifyingglass" : "minus.magnifyingglass").frame(minWidth: 24)
        }
        .buttonStyle(InkButtonStyle())
        // VoiceOver reaches every well at any size.
        .accessibilityHidden(true)
    }
}
