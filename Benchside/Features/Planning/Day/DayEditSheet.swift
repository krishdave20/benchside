import SwiftUI

/// Changes one thing in the day: what it is, how long, and when.
struct DayEditSheet: View {
    @State var id: UUID
    /// The day behind the sheet can take back a move.
    @Binding var offer: UndoOffer?
    @Environment(DayBook.self) private var book
    @Environment(\.dismiss) private var dismiss
    @State private var words: String?
    @State private var isTiming = false

    var body: some View {
        let day = book.day(at: .now)
        let task = day.tasks.first { $0.id == id }
        PlanSheet(title: Copy.text("day.change"), done: save) {
            what(task)
            if let task { length(task) } else if let row = day.rows.first(where: { $0.id == id }) {
                PlanLink(title: Copy.text("plan.row.times"), detail: ProtocolText().stepCount(row.steps.count)) { isTiming = true }
            }
            if day.rows.first(where: { $0.id == id })?.isUnderWay != true {
                when(day)
                VStack(spacing: 10) {
                    DayMoves(id: id, name: book.name(id) ?? "", offer: $offer, isLeft: day.left.contains(id), moved: { if save() { dismiss() } })
                }
                .buttonStyle(InkButtonStyle())
            }
        }
        .sheet(isPresented: $isTiming) { StepTimesView(id: id) }
    }

    private func save() -> Bool {
        if let words { book.setTask(id, words: words) }
        return true
    }

    // MARK: What

    private func what(_ task: DayBook.Task?) -> some View {
        VStack(alignment: .leading, spacing: 12) {
            if let task, !task.isToDo {
                TextField("", text: Binding { words ?? task.words } set: { words = $0 }, axis: .vertical)
                    .padding(.vertical, 12).inkField().accessibilityLabel(Copy.text("day.edit.name"))
            } else {
                Text(book.name(id) ?? "").font(Look.title(.title3))
            }
            Menu {
                if task == nil {
                    Button(Copy.text("day.added.justTask")) { id = book.makeTask(id, words: book.name(id) ?? "") }
                }
                ForEach(book.choices.filter { $0.id != id }) { item in
                    Button(item.content.name) {
                        book.makeProtocol(id, item.id)
                        (id, words) = (item.id, nil)
                    }
                }
            } label: { MenuLabel(text: Copy.text(task == nil ? "day.added.protocol" : "day.added.task"), fills: true) }
                .accessibilityLabel(Copy.text("day.edit.kind"))
        }
        .sketchCard()
    }

    // MARK: How long

    private func length(_ task: DayBook.Task) -> some View {
        let minutes = (task.seconds + 59) / 60
        return VStack(alignment: .leading, spacing: 8) {
            Stepper(
                value: Binding { minutes } set: { book.setTask(id, minutes: $0) }, in: 5...600, step: 5
            ) {
                HStack {
                    Text(Copy.text("day.edit.length"))
                    Spacer()
                    Text(Copy.text("plan.minutes", String(minutes))).font(Look.number(.body)).monospacedDigit()
                        .accessibilityLabel(PlanText().spokenMinutes(task.seconds))
                }
            }
            if task.isAbout { Text(Copy.text("day.edit.estimate")).font(.footnote).foregroundStyle(Look.faintInk) }
        }
        .sketchCard()
    }

    // MARK: When

    @ViewBuilder private func when(_ day: DayBook.Day) -> some View {
        let when = book.plan.when(id) ?? .init()
        let others = (day.rows.filter { $0.state != .done }.map { ($0.id, $0.name) } + day.tasks.filter { !$0.isExtra }.map { ($0.id, $0.words) })
            .filter { $0.0 != id }
        VStack(alignment: .leading, spacing: 14) {
            Toggle(Copy.text("day.edit.timed"), isOn: Binding { when.notBefore != nil } set: { isOn in
                let start = day.plan.blocks(of: id).first.map { day.date($0.start) } ?? day.start
                book.move(id) { $0.notBefore = isOn ? start : nil }
            })
            if let time = when.notBefore {
                DatePicker(
                    Copy.text("plan.move.time"), selection: Binding { time } set: { new in book.move(id) { $0.notBefore = new } },
                    displayedComponents: .hourAndMinute)
            }
            if !others.isEmpty {
                HStack {
                    Text(Copy.text("day.edit.after"))
                    Spacer()
                    Menu {
                        Button(Copy.text("plan.row.any")) { book.move(id) { $0.after = nil } }
                        ForEach(others, id: \.0) { other in Button(other.1) { book.move(id) { $0.after = other.0 } } }
                    } label: { MenuLabel(text: when.after.flatMap(book.name) ?? Copy.text("plan.row.any")) }
                }
            }
            Text(Copy.text("plan.move.body")).font(.footnote).foregroundStyle(Look.faintInk)
        }
        .sketchCard()
    }
}
