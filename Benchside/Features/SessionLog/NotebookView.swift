import Lexicon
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

/// The Notebook tab: a page for each divider, and one search through all of it.
struct NotebookView: View {
    let lexicon: LabLexicon
    @State private var divider = NotebookDivider.sessions
    @State private var typed = ""
    @Environment(SessionLog.self) private var log
    @Environment(TopicBook.self) private var topics
    @Environment(ItemKeeper<Stock>.self) private var shelf
    @Environment(LocationBook.self) private var places

    var body: some View {
        NavigationStack {
            Group {
                if !typed.isBlank {
                    NotebookSearch(typed: typed, lexicon: lexicon)
                } else {
                    page.safeAreaInset(edge: .top, spacing: 0) { DividerTabs(chosen: $divider) }
                }
            }
            .navigationTitle(Copy.text("tab.notebook"))
            .modifier(Searchable(isOn: !isEmpty, typed: $typed))
            .notebookPages()
        }
    }

    @ViewBuilder private var page: some View {
        switch divider {
        case .sessions: SessionsPage()
        case .notes: NotesView()
        case .meetings: MeetingsView()
        // The same page as in Tools, with the same bottles.
        case .stocks: StocksView(lexicon: lexicon)
        }
    }

    private var isEmpty: Bool {
        log.all.isEmpty && log.notes.isEmpty && topics.list.all.isEmpty && shelf.items.isEmpty && places.list.all.isEmpty
    }
}

/// There is nothing to search in an empty Notebook, so it shows no field.
private struct Searchable: ViewModifier {
    let isOn: Bool
    @Binding var typed: String

    func body(content: Content) -> some View {
        if isOn { content.searchable(text: $typed, prompt: Text(Copy.text("notebook.search"))) } else { content }
    }
}

/// Dividers standing up from the page. The chosen one is part of the page below it. With large text
/// they go past the edge and scroll, so no name is ever cut short.
private struct DividerTabs: View {
    @Binding var chosen: NotebookDivider
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    var body: some View {
        ScrollViewReader { scroll in
            ScrollView(.horizontal) {
                HStack(alignment: .bottom, spacing: 2) { ForEach(NotebookDivider.allCases, content: tab) }
                    .padding(.horizontal, 10)
                    .padding(.top, 8)
            }
            .scrollIndicators(.hidden)
            .scrollBounceBehavior(.basedOnSize, axes: .horizontal)
            .onChange(of: chosen) { _, new in
                withAnimation(reduceMotion ? nil : .snappy) { scroll.scrollTo(new, anchor: .center) }
            }
        }
        .foregroundStyle(Look.ink)
        .background(alignment: .bottom) { Look.ink.frame(height: Look.line) }
        .background(Look.page)
        .sensoryFeedback(.selection, trigger: chosen)
    }

    private func tab(_ divider: NotebookDivider) -> some View {
        let isChosen = divider == chosen
        return Button { chosen = divider } label: {
            Text(Copy.text("divider.\(divider.rawValue)"))
                .font(.system(.headline, design: .serif, weight: isChosen ? .bold : .medium))
                .fixedSize()
                .padding(.horizontal, 9)
                .frame(minHeight: isChosen ? 50 : 44)
                .background { DividerTab().fill(isChosen ? Look.card : divider.color.opacity(0.55)) }
                .overlay { DividerTab().stroke(Look.ink, style: StrokeStyle(lineWidth: Look.line, lineCap: .round)) }
                .overlay(alignment: .top) {
                    // A strip of its color stays on the chosen one, too.
                    if isChosen { Capsule().fill(divider.color).frame(height: 5).padding(.horizontal, 14).padding(.top, 7) }
                }
                .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .accessibilityAddTraits(isChosen ? .isSelected : [])
        .id(divider)
    }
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
