import SwiftUI

/// A grid of wells, tubes or caps, with letters down the side and numbers across the top. Shown
/// whole it fits the screen. Close up, each place is big enough for a gloved finger and the grid
/// scrolls both ways, bringing `focus` to the middle.
///
/// `Cell` is whatever the caller draws in each place. It also gets the size it is drawn at.
struct WellGrid<Cell: View>: View {
    let shape: GridShape
    var focus: Well?
    var isWhole = false
    @ViewBuilder let cell: (Well, CGFloat) -> Cell

    /// Apple asks for 44 points. Gloves are thicker than fingers.
    @ScaledMetric(relativeTo: .headline) private var smallest = 58
    @Environment(\.staysStill) private var staysStill

    private var sizes: GridSizes { GridSizes(shape: shape, isWhole: isWhole, smallest: smallest) }

    var body: some View {
        HugHeight(sizes: sizes) { grid }
    }

    private var grid: some View {
        GeometryReader { box in
            let size = sizes.cellSize(in: box.size)
            let gap = size > 44 ? 8.0 : 3
            ScrollViewReader { scroll in
                ScrollView([.horizontal, .vertical]) {
                    rows(size, gap)
                        .padding(GridSizes.margin)
                        // A small grid sits in the middle instead of in a corner.
                        .frame(minWidth: box.size.width, minHeight: box.size.height)
                }
                .scrollBounceBehavior(.basedOnSize, axes: [.horizontal, .vertical])
                .onAppear { if let focus { scroll.scrollTo(focus, anchor: .center) } }
                .onChange(of: focus) { _, focus in bring(focus, scroll) }
                .onChange(of: size) { bring(focus, scroll) }
            }
        }
    }

    private func rows(_ size: CGFloat, _ gap: CGFloat) -> some View {
        VStack(spacing: gap) {
            HStack(spacing: gap) {
                Color.clear.frame(width: GridSizes.edge, height: GridSizes.edge)
                ForEach(0..<shape.columns, id: \.self) { edge(String($0 + 1)).frame(width: size, height: GridSizes.edge) }
            }
            ForEach(0..<shape.rows, id: \.self) { row in
                HStack(spacing: gap) {
                    edge(String(Well(row: row, column: 0).name.prefix(1))).frame(width: GridSizes.edge, height: size)
                    ForEach(0..<shape.columns, id: \.self) { column in
                        let well = Well(row: row, column: column)
                        cell(well, size).frame(width: size, height: size).id(well)
                    }
                }
            }
        }
    }

    private func edge(_ words: String) -> some View {
        Text(words)
            .font(.system(size: 13, weight: .bold, design: .rounded))
            .foregroundStyle(Look.faintInk)
            .lineLimit(1)
            .minimumScaleFactor(0.6)
            .accessibilityHidden(true)
    }

    /// After the new size has been laid out. Before that, the place is not where it will be.
    private func bring(_ focus: Well?, _ scroll: ScrollViewProxy) {
        guard let focus else { return }
        Task { withAnimation(staysStill ? nil : .smooth) { scroll.scrollTo(focus, anchor: .center) } }
    }
}

/// How big everything is. A plain value, because SwiftUI may lay out away from the main thread.
private struct GridSizes: Sendable {
    let shape: GridShape
    let isWhole: Bool
    let smallest: CGFloat

    static let margin: CGFloat = 12
    static let edge: CGFloat = 22

    /// How tall all of it is at this width.
    func needed(_ width: CGFloat) -> CGFloat {
        let size = cellSize(in: CGSize(width: width, height: .infinity))
        let gap = size > 44 ? 8.0 : 3
        return Self.margin * 2 + Self.edge + CGFloat(shape.rows) * (size + gap)
    }

    func cellSize(in box: CGSize) -> CGFloat {
        func share(_ length: CGFloat, _ count: Int, _ gap: CGFloat) -> CGFloat {
            (length - Self.margin * 2 - Self.edge - gap * CGFloat(count)) / CGFloat(count)
        }
        func fitting(_ gap: CGFloat) -> CGFloat { min(share(box.width, shape.columns, gap), share(box.height, shape.rows, gap)) }
        let roomy = fitting(8)
        if roomy >= 44 { return min(roomy, 96) }
        return isWhole ? max(min(fitting(3), 44), 8) : max(min(smallest, 96), 44)
    }
}

/// As tall as its content needs at the width there is, and never taller than the room there is. A grid
/// then has no empty card above and below it.
private struct HugHeight: Layout {
    let sizes: GridSizes

    func sizeThatFits(proposal: ProposedViewSize, subviews: Subviews, cache: inout ()) -> CGSize {
        let size = proposal.replacingUnspecifiedDimensions(by: CGSize(width: 320, height: CGFloat.infinity))
        let width = size.width.isFinite ? size.width : 320
        return CGSize(width: width, height: max(0, min(size.height, sizes.needed(width))))
    }

    func placeSubviews(in bounds: CGRect, proposal: ProposedViewSize, subviews: Subviews, cache: inout ()) {
        for subview in subviews { subview.place(at: bounds.origin, proposal: ProposedViewSize(bounds.size)) }
    }
}

/// A circle somebody drew by hand.
struct WobblyCircle: Shape {
    func path(in rect: CGRect) -> Path {
        let (rx, ry) = (rect.width / 2 - 2, rect.height / 2 - 2)
        let points = 24
        func point(_ index: Int) -> CGPoint {
            let angle = Double(index % points) / Double(points) * 2 * .pi
            let wobble = 1 + 0.018 * sin(angle * 2 + 0.6) + 0.012 * sin(angle * 3)
            return CGPoint(x: rect.midX + rx * wobble * cos(angle), y: rect.midY + ry * wobble * sin(angle))
        }
        return Path { path in
            path.addLines((0..<points).map(point))
            path.closeSubpath()
        }
    }
}
