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
            ScrollView(.horizontal) { DividerRow(chosen: $chosen) }
                .scrollIndicators(.hidden)
                .scrollBounceBehavior(.basedOnSize, axes: .horizontal)
                .fixedSize(horizontal: false, vertical: true)
                .onChange(of: chosen) { _, new in
                    withAnimation(reduceMotion ? nil : .snappy) { scroll.scrollTo(new, anchor: .center) }
                }
                .onAppear { scroll.scrollTo(chosen, anchor: .center) }
        }
        .sensoryFeedback(.selection, trigger: chosen)
    }
}

struct DividerRow: View {
    @Binding var chosen: NotebookDivider

    var body: some View {
        HStack(alignment: .bottom, spacing: 2) { ForEach(NotebookDivider.allCases, content: tab) }
            .padding(.horizontal, 10)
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
                .font(.system(.headline, design: .serif, weight: isChosen ? .bold : .medium))
                .fixedSize()
                .padding(.horizontal, 9)
                .frame(minHeight: isChosen ? 50 : 44)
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
