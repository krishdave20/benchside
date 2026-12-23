import Lexicon
import SwiftUI

/// What the Notebook is divided into. A new part gets a case here, a color and a name.
enum NotebookDivider: String, CaseIterable, Identifiable {
    case sessions, week, stocks

    var id: Self { self }

    var color: Color {
        switch self {
        case .sessions: Look.liquid
        case .week: Look.blush
        case .stocks: Look.agar
        }
    }
}

/// The Notebook tab: the sessions, the bottles, and one search through all of it.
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
        case .week: MyWeekView()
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

/// Dividers standing up from the page. The chosen one is part of the page below it.
private struct DividerTabs: View {
    @Binding var chosen: NotebookDivider

    var body: some View {
        HStack(alignment: .bottom, spacing: 4) {
            ForEach(NotebookDivider.allCases) { divider in
                let isChosen = divider == chosen
                Button { chosen = divider } label: {
                    Text(Copy.text("divider.\(divider.rawValue)"))
                        .font(.system(.headline, design: .serif, weight: isChosen ? .bold : .medium))
                        .lineLimit(1)
                        .minimumScaleFactor(0.7)
                        .padding(.horizontal, 14)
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
            }
            Spacer(minLength: 0)
        }
        .foregroundStyle(Look.ink)
        .padding(.horizontal, 16)
        .padding(.top, 8)
        .background(alignment: .bottom) { Look.ink.frame(height: Look.line).offset(y: Look.line / 2) }
        .background(Look.page)
        .sensoryFeedback(.selection, trigger: chosen)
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
