import SwiftUI

/// Today in one list, from now until it is time to leave. It opens filled in, and everything is worked
/// out again each minute and after each change. Whatever else there is to set is behind a line or Options.
struct DayPlanView: View {
    @Environment(DayBook.self) private var book
    @Environment(CalendarBook.self) private var calendar
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @State private var sheet: DaySheet?
    @State private var following: RunLink?
    @State private var offer: UndoOffer?
    @State private var added: [DayBook.Added] = []
    @State private var leftOut: [String] = []
    @State private var showsEarlier = false

    init(added: [DayBook.Added] = []) { _added = State(initialValue: added) }

    var body: some View {
        TimelineView(.everyMinute) { moment in
            let look = book.look(at: moment.date)
            List {
                DayAddField { read in
                    let result = book.add(read.entries)
                    (added, leftOut) = (result.added, read.leftOut)
                    offer = UndoOffer(words: Copy.text("day.added.title")) {
                        result.undo()
                        added = []
                    }
                }
                .onPage(.first)
                if !added.isEmpty || !leftOut.isEmpty {
                    DayAddedCard(look: look, added: $added, leftOut: $leftOut, sheet: $sheet).onPage()
                }
                DayOffers(look: look, offer: $offer, sheet: $sheet)
                notices(look)
                earlier(at: moment.date)
                now(moment.date, look)
                lines(look)
                DayLeftOver(look: look, date: moment.date, offer: $offer, sheet: $sheet)
            }
            .animation(reduceMotion ? nil : .snappy, value: look)
            .onAppear { book.remember(look.day) }
            .onChange(of: moment.date) { book.remember(look.day) }
        }
        .inkList()
        .scrollDismissesKeyboard(.interactively)
        .offersUndo($offer)
        .navigationTitle(Copy.text("plan.title"))
        .toolbar {
            ToolbarItem(placement: .primaryAction) { Button(Copy.text("day.options")) { sheet = .options } }
        }
        .sheet(item: $sheet) { DaySheetView(sheet: $0, offer: $offer) }
        .fullScreenCover(item: $following) { FollowView(id: $0.id) }
    }

    // MARK: Over the list

    @ViewBuilder private func notices(_ look: DayBook.Look) -> some View {
        if calendar.isBlocked {
            // Without this, an empty day would look like a free one.
            Text(Copy.text("calendar.plan.blocked")).foregroundStyle(Look.faintInk).onPage()
        }
        if let late = look.late {
            HStack(alignment: .firstTextBaseline, spacing: 12) {
                Text(Copy.text("day.late", DayLineText(look).time(late))).frame(maxWidth: .infinity, alignment: .leading)
                    .accessibilityLabel(Copy.text("day.late", DayLineText(look).time(late, spoken: true)))
                Button(Copy.text("day.late.ok")) { book.acceptDelay() }
                    .buttonStyle(.borderless).font(.headline).foregroundStyle(Look.accent).frame(minWidth: 44, minHeight: 44)
            }
            .onPage()
        }
    }

    @ViewBuilder private func earlier(at date: Date) -> some View {
        let done = book.earlier(at: date)
        if !done.isEmpty {
            Button { showsEarlier.toggle() } label: {
                HStack(spacing: 6) {
                    Text(ProtocolText().counted("day.earlier", done.count))
                    Image(systemName: showsEarlier ? "chevron.up" : "chevron.down").imageScale(.small).accessibilityHidden(true)
                }
                .foregroundStyle(Look.faintInk)
                .frame(maxWidth: .infinity, minHeight: 44, alignment: .leading)
                .contentShape(Rectangle())
            }
            .buttonStyle(.plain)
            .onPage()
            if showsEarlier {
                ForEach(Array(done.enumerated()), id: \.element.id) { index, item in
                    DayEarlierRow(item: item, offer: $offer).onSheet(row: index, of: done.count)
                }
            }
        }
    }

    private func now(_ date: Date, _ look: DayBook.Look) -> some View {
        HStack(spacing: 10) {
            Text(Copy.text("day.now", date.formatted(date: .omitted, time: .shortened)))
                .font(Look.number(.headline)).monospacedDigit().foregroundStyle(Look.accent)
            Look.accent.frame(height: 2).accessibilityHidden(true)
        }
        .accessibilityElement(children: .combine)
        .accessibilityAddTraits(.isHeader)
        .onPage(.title)
    }

    // MARK: The list

    @ViewBuilder private func lines(_ look: DayBook.Look) -> some View {
        let lines = look.lines
        if lines.allSatisfy({ $0.kind == .lunch || $0.kind == .leave }), look.day.left.isEmpty {
            VStack(spacing: 14) {
                Labware(kind: .clipboard, mood: .thinking).frame(height: 110)
                Text(Copy.text("day.empty")).multilineTextAlignment(.center)
            }
            .frame(maxWidth: .infinity)
            .onPage()
        }
        ForEach(Array(lines.enumerated()), id: \.element.id) { index, line in
            DayLineRow(line: line, look: look, offer: $offer, sheet: $sheet) { id in
                following = (try? book.start(id)).flatMap { $0 }.map(RunLink.init)
            }
            .onSheet(row: index, of: lines.count, hasIcon: false)
            .moveDisabled(look.movable(line) == nil)
        }
        .onMove { from, to in
            guard let index = from.first, let id = look.movable(lines[index]), to != index, to != index + 1 else { return }
            let undo = book.move(id, below: to == 0 ? nil : lines[to - 1], in: look.day)
            offer = UndoOffer(words: Copy.text("day.moved", look.name(id)), undo: undo)
        }
    }
}

extension DayBook.Look {
    /// What a line moves with. Only what has not begun can be moved, and by its first line.
    func movable(_ line: DayLine) -> UUID? {
        switch line.kind {
        case .task(let id): id
        case .work(let id, let placed):
            day.rows.contains { $0.id == id && $0.state == .waiting && $0.placed.first == placed.first } ? id : nil
        default: nil
        }
    }
}

/// Something done earlier today. A tick can be taken back.
private struct DayEarlierRow: View {
    let item: DayBook.Earlier
    @Binding var offer: UndoOffer?
    @Environment(DayBook.self) private var book

    var body: some View {
        HStack(spacing: 10) {
            if case .task = item.kind {
                TickButton(isDone: true, label: item.words) { book.setDone(item.id, false) }
            } else {
                Image(systemName: "checkmark").foregroundStyle(Look.accent).frame(minWidth: 44, minHeight: 44).accessibilityHidden(true)
            }
            Text(item.words).foregroundStyle(Look.faintInk).frame(maxWidth: .infinity, alignment: .leading)
            Text(item.at.formatted(date: .omitted, time: .shortened)).font(Look.number(.subheadline)).monospacedDigit()
                .foregroundStyle(Look.faintInk)
        }
    }
}
