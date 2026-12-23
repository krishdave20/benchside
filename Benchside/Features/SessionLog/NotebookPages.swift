import SwiftUI

enum NotebookPage: Hashable {
    case session(Session.ID)
    case calculation(LoggedCalculation)
    case topic(Topic.ID)
    case loose
    case ran(ProtocolShelf.ID)
    case run(ProtocolRun.ID)
}

extension View {
    func notebookPages() -> some View {
        navigationDestination(for: NotebookPage.self) { page in
            switch page {
            case .session(let id): SessionView(id: id)
            case .topic(let id): TopicPage(id: id)
            case .loose: LoosePages()
            case .ran(let id): ProtocolSessions(id: id)
            case .run(let id): PastRunPage(id: id)
            case .calculation(let made):
                ScrollView {
                    VStack(alignment: .leading, spacing: 16) {
                        RecordView(record: made.record, reagent: made.reagent)
                        if let bottle = made.bottle { Text(Copy.text("entry.bottle", bottle.name)) }
                    }
                    .sketchCard()
                    .padding(20)
                }
                .background { PageBackground() }
                .foregroundStyle(Look.ink)
                .navigationTitle(SessionText().title(.calculation(made)))
                .navigationBarTitleDisplayMode(.inline)
            }
        }
    }

    func notebookList() -> some View { inkList().undoBar().modifier(TopicUndo()) }
}

struct TopicUndo: ViewModifier {
    @Environment(TopicBook.self) private var topics

    func body(content: Content) -> some View {
        // `@Bindable` makes `$topics` available, because an environment value has no bindings itself.
        @Bindable var topics = topics
        content.offersUndo($topics.offer)
    }
}

/// Said wherever the record is shown, because it changes what someone writes down on paper.
struct LogNotice: View {
    @Environment(SessionLog.self) private var log
    @Environment(TopicBook.self) private var topics

    var body: some View {
        if log.isNotSaved || topics.keeper.notice == .notSaved { label(Copy.text("log.notSaved")) }
        if unreadable > 0 { label(SessionText().count("log.unreadable", unreadable)) }
    }

    private var unreadable: Int {
        if case .unreadable(let count) = topics.keeper.notice { log.unreadable + count } else { log.unreadable }
    }

    private func label(_ words: String) -> some View {
        Label(words, systemImage: "exclamationmark.triangle.fill").symbolRenderingMode(.multicolor).font(.callout)
    }
}

/// A drawing, a line, and sometimes one thing to do.
struct EmptyPage<Action: View>: View {
    let title: String
    var detail: String?
    let labware: Labware.Kind
    @ViewBuilder let action: Action

    var body: some View {
        VStack(spacing: 14) {
            Labware(kind: labware, mood: .asleep).frame(height: 150).lands()
            Text(Copy.text(title)).font(Look.title(.title2)).accessibilityAddTraits(.isHeader)
            if let detail { Text(Copy.text(detail)).foregroundStyle(Look.faintInk) }
            action.padding(.top, 8)
        }
        .multilineTextAlignment(.center)
        .foregroundStyle(Look.ink)
        .padding(.vertical, 20)
        .frame(maxWidth: .infinity)
        .onPage()
    }
}

/// A row that opens a page of the Notebook.
struct NotebookLine: View {
    let name: String
    let symbol: String
    var detail: String?

    var body: some View {
        Label {
            VStack(alignment: .leading, spacing: 2) {
                Text(name).font(.system(.title3, design: .rounded, weight: .semibold))
                if let detail { Text(detail).font(.subheadline).foregroundStyle(Look.faintInk) }
            }
        } icon: {
            Image(systemName: symbol).foregroundStyle(Look.accent)
        }
        .frame(minHeight: 44)
        .accessibilityElement(children: .combine)
    }
}

/// A heading between two sheets.
struct SheetTitle: View {
    private let words: String
    private let isFirst: Bool

    /// `isFirst` is for one at the very top of a page.
    init(_ key: String, isFirst: Bool = false) { self.init(words: Copy.text(key), isFirst: isFirst) }
    init(words: String, isFirst: Bool = false) { (self.words, self.isFirst) = (words, isFirst) }

    var body: some View {
        Text(words).font(Look.title(.title2)).accessibilityAddTraits(.isHeader).onPage(isFirst ? .first : .title)
    }
}
