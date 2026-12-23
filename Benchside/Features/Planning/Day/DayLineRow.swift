import SwiftUI

/// One line of the day: when, what, and the one thing to do about it.
struct DayLineRow: View {
    let line: DayLine
    let look: DayBook.Look
    @Binding var offer: UndoOffer?
    @Binding var sheet: DaySheet?
    /// Starts a protocol, or opens its run.
    let follow: (UUID) -> Void
    @Environment(DayBook.self) private var book
    @Environment(CalendarBook.self) private var calendar
    @Environment(\.dynamicTypeSize) private var size
    @ScaledMetric(relativeTo: .headline) private var timeWidth = 78
    @State private var draft: EventDraft?

    private var text: DayLineText { DayLineText(look) }

    var body: some View {
        let layout = size.isAccessibilitySize
            ? AnyLayout(VStackLayout(alignment: .leading, spacing: 6)) : AnyLayout(HStackLayout(alignment: .top, spacing: 10))
        layout {
            Text(text.start(line)).font(Look.number(.headline)).monospacedDigit().foregroundStyle(Look.accent)
                .frame(width: size.isAccessibilitySize ? nil : timeWidth, alignment: .leading)
                .padding(.top, 2)
                .accessibilityHidden(true)
            HStack(alignment: .top, spacing: 4) {
                VStack(alignment: .leading, spacing: 8) {
                    if let tap { Button(action: tap) { words }.buttonStyle(.plain).accessibilityHint(hint) } else { words }
                    ForEach(text.problems(line), id: \.self) { ProblemLabel(text: $0) }
                    action
                }
                trailing
            }
            // While something else waits. The bar says so without words.
            .padding(.leading, line.during == nil ? 0 : 10)
            .overlay(alignment: .leading) { if line.during != nil { Look.accent.opacity(0.5).frame(width: 3).accessibilityHidden(true) } }
        }
        .addsToCalendar($draft)
    }

    private var words: some View {
        VStack(alignment: .leading, spacing: 3) {
            Text(text.title(line)).font(Look.title(.headline))
            if let detail = text.detail(line) { Text(detail).font(.subheadline).foregroundStyle(Look.faintInk) }
            HStack(spacing: 6) {
                if let length = text.length(line) { Text(length).monospacedDigit() }
                if line.isUnset { Label(Copy.text("day.unset"), systemImage: "questionmark.circle") }
                if let state { Text(state).foregroundStyle(Look.accent).fontWeight(.semibold) }
            }
            .font(.subheadline)
        }
        .multilineTextAlignment(.leading)
        .frame(maxWidth: .infinity, minHeight: 44, alignment: .topLeading)
        .contentShape(Rectangle())
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(text.spoken(line))
    }

    // MARK: Tapping it

    private func row(_ id: UUID) -> DayBook.Row? { look.day.rows.first { $0.id == id } }

    private var tap: (() -> Void)? {
        switch line.kind {
        case .work(let id, _), .wait(let id, _): { follow(id) }
        case .task(let id): { sheet = .edit(id) }
        case .meeting(let id): { sheet = .meeting(id) }
        case .lunch, .leave: { sheet = .options }
        case .prep(let needs): { sheet = .prep(needs.map(\.id)) }
        case .thaw: { sheet = .thaw }
        case .reminder: { sheet = .reminders }
        case .timer: nil
        }
    }

    /// What a tap does to a protocol, in a word at the end of the line.
    private var state: String? {
        guard case .work(let id, let placed) = line.kind, let row = row(id), row.placed.first == placed.first else { return nil }
        return Copy.text(row.isUnderWay ? "day.go" : "day.start")
    }

    private var hint: String {
        guard case .work(let id, _) = line.kind, let row = row(id) else { return "" }
        return Copy.text(row.isUnderWay ? "plan.row.resume" : "plan.row.start")
    }

    // MARK: Buttons

    @ViewBuilder private var action: some View {
        if case .wait(let id, let placed) = line.kind, let row = row(id), let step = row.steps.first(where: { $0.id == placed.block.step }) {
            if line.isUnset {
                Button(Copy.text("day.set")) { sheet = .time(id, step) }.buttonStyle(InkButtonStyle())
            } else if row.isUnderWay, row.steps.first?.id == step.id, row.timer == nil, step.timer != nil {
                Button { book.startTimer(id) } label: { Label(Copy.text("day.timer.start"), systemImage: "timer") }
                    .buttonStyle(InkButtonStyle())
            }
        }
    }

    @ViewBuilder private var trailing: some View {
        switch line.kind {
        case .task(let id):
            // Later, tomorrow and the rest are a tap on the line away, which leaves room for the words.
            TickButton(isDone: false, label: look.name(id)) {
                offer = UndoOffer(words: Copy.text("day.ticked", look.name(id)), undo: book.setDone(id, true))
            }
        case .work(let id, _): if look.movable(line) != nil { menu(id) }
        case .thaw(let id):
            TickButton(isDone: false, label: text.title(line)) {
                offer = UndoOffer(words: Copy.text("prep.ready"), undo: book.settleThaw(id))
            }
        case .prep(let needs):
            TickButton(isDone: false, label: text.title(line)) {
                let undo = needs.map { book.settle($0) }
                offer = UndoOffer(words: Copy.text("prep.ready")) { for undo in undo { undo() } }
            }
        default: EmptyView()
        }
    }

    private func menu(_ id: UUID) -> some View {
        MoreMenu(about: look.name(id)) {
            DayMoves(id: id, name: look.name(id), offer: $offer)
            Button(Copy.text("day.change"), systemImage: "slider.horizontal.3") { sheet = .edit(id) }
            if calendar.isOn, let row = row(id), let event = EventDraft(row, in: look.day) {
                Button(Copy.text("calendar.add"), systemImage: "calendar.badge.plus") { draft = event }
            }
        }
    }
}

/// Later, tomorrow, or not at all.
struct DayMoves: View {
    let id: UUID
    let name: String
    @Binding var offer: UndoOffer?
    var isLeft = false
    var moved: () -> Void = {}
    @Environment(DayBook.self) private var book

    var body: some View {
        if !isLeft { button("day.later", "arrow.down", said: "day.moved") { book.later(id) } }
        button("day.tomorrow", "sunrise", said: "day.putOff") { book.putOff(id) }
        // A to-do goes when it is ticked or deleted in My week, so here it can only wait.
        if book.canDrop(id) { button("plan.row.remove", "minus.circle", said: "day.dropped") { book.drop(id) } }
    }

    private func button(_ key: String, _ symbol: String, said: String, _ act: @escaping () -> DayBook.Undo) -> some View {
        Button {
            offer = UndoOffer(words: Copy.text(said, name), undo: act())
            moved()
        } label: { Label(Copy.text(key), systemImage: symbol).frame(maxWidth: .infinity) }
    }
}
