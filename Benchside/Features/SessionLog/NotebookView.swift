import Lexicon
import SwiftUI

/// The Notebook tab: a page for each divider, and one search through all of it.
///
/// The title, the paper, the add button, the search and Undo belong to the Notebook. A page is only a
/// list. All pages that have been opened stay in place, so each keeps its scroll position.
struct NotebookView: View {
    let lexicon: LabLexicon
    @State private var divider: NotebookDivider
    /// A page is made the first time someone goes there.
    @State private var opened: Set<NotebookDivider>
    @State private var typed = ""
    @State private var isWriting = false
    @State private var meeting: LabMeeting?
    @State private var bottle: StockDraft?
    @State private var offer: UndoOffer?
    @Environment(MyWeek.self) private var week
    @Environment(ProfileKeeper.self) private var profile

    init(lexicon: LabLexicon, divider: NotebookDivider = .sessions) {
        self.lexicon = lexicon
        _divider = State(initialValue: divider)
        _opened = State(initialValue: [divider])
    }

    private var isSearching: Bool { !typed.isBlank }

    var body: some View {
        NavigationStack {
            VStack(spacing: 0) {
                if !isSearching { DividerTabs(chosen: $divider) }
                ZStack {
                    ForEach(NotebookDivider.allCases.filter(opened.contains)) { one in
                        let isInFront = one == divider && !isSearching
                        page(one)
                            .opacity(isInFront ? 1 : 0)
                            .allowsHitTesting(isInFront)
                            .accessibilityHidden(!isInFront)
                    }
                    if isSearching { NotebookSearch(typed: typed, lexicon: lexicon) }
                }
            }
            .undoBar()
            .modifier(TopicUndo())
            // One sheet of paper behind everything, up to the top of the screen.
            .background { PageBackground() }
            .toolbarBackground(.hidden, for: .navigationBar)
            .navigationTitle(Copy.text("tab.notebook"))
            // Neither this title nor the field moves, so the dividers stay put while a page scrolls.
            .navigationBarTitleDisplayMode(.inline)
            // At the top on every version. Left alone, newer ones put it at the bottom, over the Undo bar.
            .searchable(
                text: $typed, placement: .navigationBarDrawer(displayMode: .always), prompt: Text(Copy.text("notebook.search")))
            .toolbar {
                // Without a background, the bar forgets the serif titles of the other pages.
                ToolbarItem(placement: .principal) {
                    Text(Copy.text("tab.notebook")).font(Look.title(.headline)).foregroundStyle(Look.ink).accessibilityAddTraits(.isHeader)
                }
                ToolbarItem(placement: .topBarLeading) { TalkButton() }
                ToolbarItem(placement: .primaryAction) { addButton }
            }
            .notebookPages()
        }
        .onChange(of: divider) { _, new in opened.insert(new) }
        .sheet(isPresented: $isWriting) { NoteSheet() }
        .sheet(item: $meeting) { MeetingEditor(meeting: $0) }
        .sheet(item: $bottle) { StockEditor(draft: $0, deleted: { offer = $0 }, takesLists: true) }
        .offersUndo($offer)
    }

    @ViewBuilder private func page(_ divider: NotebookDivider) -> some View {
        switch divider {
        case .sessions: SessionsPage()
        case .notes: NotesView()
        case .meetings: MeetingsView()
        // The same page as in Tools, with the same bottles.
        case .stocks: StocksView(lexicon: lexicon, isDivider: true)
        }
    }

    /// Always one button in the same place. What it adds goes with the page.
    private var addButton: some View {
        Button {
            switch divider {
            case .sessions, .notes: isWriting = true
            case .meetings: meeting = LabMeeting(day: CalendarDay(week.now()))
            case .stocks: bottle = StockDraft(initials: profile.profile.initials)
            }
        } label: {
            switch divider {
            case .sessions, .notes: Label(Copy.text("home.write"), systemImage: "square.and.pencil")
            case .meetings: Label(Copy.text("week.meeting.new"), systemImage: "plus")
            case .stocks: Label(Copy.text("stock.add"), systemImage: "plus")
            }
        }
    }
}

/// "Sort by Recent", in small letters. A tap shows the other choices.
struct QuietMenu<Value: Hashable>: View {
    let title: String
    @Binding var value: Value
    let choices: [Value]
    /// For a long name, such as a date with a time.
    let canBreak: Bool
    /// Only the choice, without "Sort by", where there is little room. VoiceOver says both.
    let isShort: Bool
    let name: (Value) -> String
    @Environment(\.dynamicTypeSize) private var typeSize

    init(
        _ key: String, value: Binding<Value>, choices: [Value], canBreak: Bool = false, isShort: Bool = false,
        name: @escaping (Value) -> String
    ) {
        title = Copy.text(key)
        self.canBreak = canBreak
        self.isShort = isShort
        _value = value
        self.choices = choices
        self.name = name
    }

    var body: some View {
        Menu {
            Picker(title, selection: $value) { ForEach(choices, id: \.self) { Text(name($0)).tag($0) } }
        } label: {
            // On one line if it fits, and stacked if the text is large.
            ViewThatFits(in: .horizontal) {
                HStack(spacing: 5) { words }
                VStack(alignment: .leading, spacing: 2) { words }
            }
            .font(.subheadline)
            .multilineTextAlignment(.leading)
            // A menu can offer its words a little less room than they asked for, which would break them in two.
            .fixedSize(horizontal: !canBreak && !typeSize.isAccessibilitySize, vertical: false)
            .frame(minHeight: 44)
            .contentShape(Rectangle())
        }
        // In a list, a plain button would also react to a tap anywhere in the row.
        .buttonStyle(.borderless)
        .accessibilityLabel(title)
        .accessibilityValue(name(value))
    }

    @ViewBuilder private var words: some View {
        if !isShort { Text(title).foregroundStyle(Look.faintInk) }
        HStack(spacing: 5) {
            Text(name(value)).fontWeight(.semibold)
            Image(systemName: "chevron.up.chevron.down").imageScale(.small)
        }
        .foregroundStyle(Look.accent)
    }
}
