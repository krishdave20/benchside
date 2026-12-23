import Lexicon
import SwiftUI

/// Everything that fits the words, one sheet for each kind. A result is the saved thing itself, so
/// opening or changing it here is the same as anywhere else.
struct NotebookSearch: View {
    let typed: String
    let lexicon: LabLexicon
    @State private var label: StockDraft?
    @State private var kit: KitDraft?
    @State private var offer: UndoOffer?
    @Environment(SessionLog.self) private var log
    @Environment(TopicBook.self) private var topics
    @Environment(ItemKeeper<Stock>.self) private var shelf
    @Environment(LocationBook.self) private var places
    @Environment(LabThings.self) private var lab
    @Environment(ItemKeeper<SavedProtocol>.self) private var library
    @Environment(ItemKeeper<PlateSheet>.self) private var plates
    @Environment(ProtocolDesk.self) private var desk
    @Environment(MyWeek.self) private var week

    var body: some View {
        let found = finder.search(typed)
        let question = NotebookQuestion(typed)
        // Plain words first look for things with all of them. A question goes to the entries.
        let asks = !question.words.isEmpty && (question.isQuestion || found.isEmpty)
        List {
            if asks { AskNotebook(question: question) }
            if found.isEmpty, !asks { Text(Copy.text("notebook.search.none", typed)).foregroundStyle(Look.faintInk).onPage() }
            ForEach(KeptThing.Kind.allCases, id: \.self) { kind in
                let things = found.filter { $0.kind == kind }
                if !things.isEmpty { SheetTitle("notebook.found.\(kind.rawValue)") }
                ForEach(Array(things.enumerated()), id: \.element.id) { index, thing in
                    row(thing).onSheet(row: index, of: things.count)
                }
            }
        }
        .inkList(drawsPaper: false)
        .scrollDismissesKeyboard(.immediately)
        .offersUndo($offer)
        .sheet(item: $label) { draft in StockEditor(draft: draft, deleted: { offer = $0 }) }
        .sheet(item: $kit) { draft in KitEditor(draft: draft, deleted: { offer = $0 }) }
    }

    private var finder: KeptFinder {
        KeptFinder(
            stocks: shelf.items, places: places.list, lexicon: lexicon, sessions: log.all, notes: log.notes, topics: topics.list,
            kits: lab.kits.items, recipes: lab.recipes.items, protocols: library.items, runs: desk.everyRun,
            plates: plates.items.map(\.map), meetings: week.comingMeetings + week.pastMeetings)
    }

    @ViewBuilder private func row(_ thing: KeptThing) -> some View {
        switch thing {
        case .savedProtocol(let item):
            NavigationLink { PinnedProtocolPage(PinnedProtocol(id: item.id)) } label: { name(item.content.name, "list.clipboard") }
        case .run(let item): RunRow(item: item, offer: $offer)
        case .meeting(let meeting):
            NavigationLink { MeetingView(id: meeting.id) } label: {
                WeekRow(
                    title: Copy.text("week.meeting.kind.\(meeting.kind.rawValue)"), symbol: "person.2.wave.2",
                    detail: MyWeekText().when(meeting))
            }
        case .plate(let map):
            NavigationLink { PlatePage(id: map.id) } label: { name(PlateText().title(map), "circle.grid.3x3") }
        case .session(let session): SessionRow(session: session)
        case .note(let note): EntryRow(entry: note, showsDay: true)
        case .topic(let topic):
            NavigationLink(value: NotebookPage.topic(topic.id)) { name(topics.list.label(topic.id) ?? topic.name, "bookmark.fill") }
        case .stock(let stock):
            Button { label = StockDraft(stock) } label: { BottleRow(stock: stock, twins: 1) }
                .buttonStyle(.plain)
                .accessibilityHint(Copy.text("stock.edit.hint"))
        case .location(let location):
            NavigationLink { LocationPage(id: location.id) { offer = $0 } } label: {
                name(places.list.label(location.id) ?? location.name, "mappin.and.ellipse")
            }
        case .kit(let found):
            Button { kit = KitDraft(found) } label: { KitRow(kit: found) }
                .buttonStyle(.plain)
                .accessibilityHint(Copy.text("kit.edit.hint"))
        case .recipe(let recipe):
            NavigationLink { RecipePage(id: recipe.id, volume: recipe.volume, lexicon: lexicon) { offer = $0 } } label: {
                name(recipe.name, "flask")
            }
        }
    }

    private func name(_ words: String, _ symbol: String) -> some View {
        Label(words, systemImage: symbol).font(.system(.title3, design: .rounded, weight: .semibold)).frame(minHeight: 44)
    }
}
