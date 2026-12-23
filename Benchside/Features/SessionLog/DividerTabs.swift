import SwiftUI

/// What the Notebook is divided into. A new part gets a case here, a color and a name.
enum NotebookDivider: String, CaseIterable, Identifiable {
    case sessions, notes, meetings, stocks

    var id: Self { self }

    var color: Color {
        switch self {
        case .sessions: Look.liquid
        case .notes: Look.leaf
        case .meetings: Look.blush
        case .stocks: Look.agar
        }
    }
}

/// Dividers standing up from the page. The chosen one opens onto the paper below it, and the line
/// along the foot of the others stops there. With large text they go past the edge and scroll, so no
/// name is ever cut short.
struct DividerTabs: View {
    @Binding var chosen: NotebookDivider
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    var body: some View {
        ScrollViewReader { scroll in
            ViewThatFits(in: .horizontal) {
                DividerRow(chosen: $chosen)
                ScrollView(.horizontal) { DividerRow(chosen: $chosen) }
                    .scrollIndicators(.hidden)
                    .fixedSize(horizontal: false, vertical: true)
                    .onChange(of: chosen) { _, new in
                        withAnimation(reduceMotion ? nil : .snappy) { scroll.scrollTo(new, anchor: .center) }
                    }
                    .onAppear { scroll.scrollTo(chosen, anchor: .center) }
            }
        }
        .buzzes(.selection, trigger: chosen)
    }
}

struct DividerRow: View {
    @Binding var chosen: NotebookDivider

    var body: some View {
        SpreadRow(spacing: 2) { ForEach(NotebookDivider.allCases, content: tab) }
            // In line with the sheets below.
            .padding(.horizontal, 20)
            .padding(.top, 6)
            .foregroundStyle(Look.ink)
            .overlayPreferenceValue(ChosenTab.self) { anchor in
                GeometryReader { row in
                    if let tab = anchor.map({ row[$0] }) { foot(around: tab, height: row.size.height) }
                }
                .allowsHitTesting(false)
            }
    }

    /// Far past both ends, so it reaches the edges of any screen.
    private func foot(around tab: CGRect, height: CGFloat) -> some View {
        Path { path in
            let y = height - Look.line / 2
            path.move(to: CGPoint(x: -2000, y: y))
            path.addLine(to: CGPoint(x: tab.minX, y: y))
            path.move(to: CGPoint(x: tab.maxX, y: y))
            path.addLine(to: CGPoint(x: tab.maxX + 4000, y: y))
        }
        .stroke(Look.ink, style: StrokeStyle(lineWidth: Look.line, lineCap: .round))
    }

    private func tab(_ divider: NotebookDivider) -> some View {
        let isChosen = divider == chosen
        return Button { chosen = divider } label: {
            Text(Copy.text("divider.\(divider.rawValue)"))
                .font(.system(.subheadline, design: .serif, weight: isChosen ? .bold : .semibold))
                .fixedSize()
                .padding(.horizontal, 8)
                .frame(maxWidth: .infinity, minHeight: isChosen ? 50 : 44)
                .background { if !isChosen { DividerTab().fill(divider.color.opacity(0.55)) } }
                .overlay { DividerTab().stroke(Look.ink, style: StrokeStyle(lineWidth: Look.line, lineCap: .round)) }
                .overlay(alignment: .top) {
                    // A strip of its color stays on the chosen one, too.
                    if isChosen { Capsule().fill(divider.color).frame(height: 5).padding(.horizontal, 14).padding(.top, 7) }
                }
                .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .accessibilityAddTraits(isChosen ? .isSelected : [])
        .anchorPreference(key: ChosenTab.self, value: .bounds) { isChosen ? $0 : nil }
        .id(divider)
    }
}

/// Side by side on one foot. Room that is left over is shared out evenly, so the row fills the page.
private struct SpreadRow: Layout {
    let spacing: CGFloat

    private func sizes(_ subviews: Subviews) -> [CGSize] { subviews.map { $0.sizeThatFits(.unspecified) } }

    private func width(_ sizes: [CGSize]) -> CGFloat {
        sizes.map(\.width).reduce(0, +) + spacing * CGFloat(max(0, sizes.count - 1))
    }

    func sizeThatFits(proposal: ProposedViewSize, subviews: Subviews, cache: inout ()) -> CGSize {
        let sizes = sizes(subviews)
        let least = width(sizes)
        let offered = proposal.width.flatMap { $0.isFinite ? $0 : nil } ?? least
        return CGSize(width: max(least, offered), height: sizes.map(\.height).max() ?? 0)
    }

    func placeSubviews(in bounds: CGRect, proposal: ProposedViewSize, subviews: Subviews, cache: inout ()) {
        let sizes = sizes(subviews)
        let extra = max(0, bounds.width - width(sizes)) / CGFloat(max(1, sizes.count))
        var x = bounds.minX
        for (subview, size) in zip(subviews, sizes) {
            let wide = size.width + extra
            subview.place(
                at: CGPoint(x: x, y: bounds.maxY), anchor: .bottomLeading, proposal: ProposedViewSize(width: wide, height: size.height))
            x += wide + spacing
        }
    }
}

private struct ChosenTab: PreferenceKey {
    static var defaultValue: Anchor<CGRect>? { nil }
    static func reduce(value: inout Anchor<CGRect>?, nextValue: () -> Anchor<CGRect>?) { value = value ?? nextValue() }
}

/// Round at the top and open at the foot.
private struct DividerTab: Shape {
    func path(in rect: CGRect) -> Path {
        Path { path in
            path.move(to: CGPoint(x: rect.minX, y: rect.maxY))
            path.addLine(to: CGPoint(x: rect.minX + 3, y: rect.minY + 12))
            path.addQuadCurve(to: CGPoint(x: rect.minX + 15, y: rect.minY), control: CGPoint(x: rect.minX + 3, y: rect.minY))
            path.addLine(to: CGPoint(x: rect.maxX - 15, y: rect.minY + 1))
            path.addQuadCurve(to: CGPoint(x: rect.maxX - 3, y: rect.minY + 12), control: CGPoint(x: rect.maxX - 3, y: rect.minY))
            path.addLine(to: CGPoint(x: rect.maxX, y: rect.maxY))
        }
    }
}
