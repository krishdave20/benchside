import SwiftUI

/// What to get ready, and by when. Each one is a suggestion to take, move or drop.
struct PrepCard: View {
    let day: DayBook.Day
    let prep: PrepPlanner.Plan
    @Binding var offer: UndoOffer?
    @Environment(DayBook.self) private var book
    @State private var moving: Moving?
    @State private var isSettingLeads = false
    private let text = PlanText()
    private let words = ReadyText()

    private struct Moving: Identifiable {
        let id: PrepPlanner.Need.ID
        let title: String
        let date: Date
        let isMoved: Bool
    }

    var body: some View {
        // A group, so a sheet stays open if the last thing on the list goes.
        Group { if !prep.isEmpty { card } }
            .sheet(item: $moving) { moving in
                PrepMoveSheet(title: moving.title, date: moving.date, earliest: day.start, isMoved: moving.isMoved) {
                    book.move(moving.id, to: $0)
                }
            }
            .sheet(isPresented: $isSettingLeads) { PlanSheet(title: Copy.text("prep.leads")) { ReadyLeadRows() } }
    }

    private var card: some View {
        VStack(alignment: .leading, spacing: 18) {
            Text(Copy.text("protocol.ready.title")).font(Look.title(.title3)).accessibilityAddTraits(.isHeader)
            ForEach(prep.groups, id: \.first?.id) { group in
                VStack(alignment: .leading, spacing: 10) {
                    if let first = group.first { time(first) }
                    ForEach(group) { item in
                        line(item.need, at: item.at)
                        notes(item)
                    }
                }
            }
            ForEach(untimed, id: \.first?.id) { needs in
                VStack(alignment: .leading, spacing: 10) {
                    if let first = needs.first { Text(when(first)).font(.headline).foregroundStyle(Look.accent) }
                    ForEach(needs) { line($0, at: nil) }
                }
            }
            ForEach(prep.rivals, id: \.self) { ProblemLabel(text: rivalry($0)) }
            Text(Copy.text("prep.scope")).font(.footnote).foregroundStyle(Look.faintInk)
            Button { isSettingLeads = true } label: { Text(Copy.text("prep.leads")).frame(maxWidth: .infinity) }
                .buttonStyle(InkButtonStyle())
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .sketchCard()
    }

    // MARK: When

    private func time(_ item: PrepPlanner.Item) -> some View {
        let isNow = day.date(item.at).timeIntervalSince(day.start) < 60 && day.start <= .now
        let words = isNow ? Copy.text("prep.now") : Copy.text(item.need.moved == nil ? "prep.by" : "prep.at", clock(item.at))
        return Text(words).font(Look.number(.headline)).monospacedDigit().foregroundStyle(Look.accent)
    }

    /// Things for the same moment go under one heading, in the order they came.
    private var untimed: [[PrepPlanner.Need]] {
        prep.untimed.reduce(into: []) { groups, need in
            if let same = groups.firstIndex(where: { $0.first.map(when) == when(need) }) {
                groups[same].append(need)
            } else {
                groups.append([need])
            }
        }
    }

    private func when(_ need: PrepPlanner.Need) -> String {
        guard let step = need.after else { return Copy.text("prep.unplaced") }
        return step.isInHand ? Copy.text("prep.now") : Copy.text("prep.when", step.name)
    }

    private func clock(_ seconds: Int) -> String { text.time(day.date(seconds), on: day.start) }

    // MARK: What

    private func line(_ need: PrepPlanner.Need, at seconds: Int?) -> some View {
        let screen = words.line(need.ahead.preparation, need.ahead.step, number: need.number)
        return HStack(alignment: .top, spacing: 8) {
            VStack(alignment: .leading, spacing: 2) {
                Label(screen, systemImage: words.symbol(need.ahead.preparation.kind))
                    .accessibilityLabel(words.line(need.ahead.preparation, need.ahead.step, number: need.number, spoken: true))
                Text(name(need.job)).font(.subheadline).foregroundStyle(Look.faintInk)
            }
            Spacer(minLength: 0)
            Menu {
                Button(Copy.text("protocol.ready.gotIt"), systemImage: "checkmark") { settle(need, "prep.ready") }
                if let seconds {
                    Button(Copy.text("prep.move"), systemImage: "clock") {
                        moving = Moving(id: need.id, title: screen, date: day.date(seconds), isMoved: need.moved != nil)
                    }
                }
                Button(Copy.text("prep.skip"), systemImage: "minus.circle") { settle(need, "prep.skipped") }
            } label: {
                Image(systemName: "ellipsis").font(.headline).foregroundStyle(Look.accent)
                    .frame(width: 44, height: 44).contentShape(Rectangle())
            }
            .accessibilityLabel(Copy.text("plan.row.options", screen))
        }
    }

    private func settle(_ need: PrepPlanner.Need, _ key: String) {
        offer = UndoOffer(words: Copy.text(key), undo: book.settle(need))
    }

    private func name(_ job: UUID) -> String { day.rows.first { $0.id == job }?.name ?? "" }

    // MARK: What is odd about it

    @ViewBuilder private func notes(_ item: PrepPlanner.Item) -> some View {
        if let clash = item.clash {
            VStack(alignment: .leading, spacing: 10) {
                ProblemLabel(text: inTheWay(clash.what))
                if let before = clash.before { choice("prep.before", before, item) }
                choice("prep.during", clash.during, item)
                choice("prep.after", clash.after, item)
            }
        } else if item.isEarly {
            Text(Copy.text("prep.early")).font(.subheadline).foregroundStyle(Look.faintInk)
        }
        if item.isShort {
            Text(Copy.text("prep.short", text.minutes(item.leaves, up: false), text.minutes(item.need.lead)))
                .font(.subheadline)
                .accessibilityLabel(Copy.text("prep.short", text.spokenMinutes(item.leaves, up: false), text.spokenMinutes(item.need.lead)))
        }
    }

    private func inTheWay(_ what: PrepPlanner.Obstacle) -> String {
        switch what {
        case .work(let step): Copy.text("prep.clash", step)
        case .meeting(let title): Copy.text("prep.clash.meeting", title)
        case .lunch: Copy.text("prep.clash.lunch")
        }
    }

    private func choice(_ key: String, _ seconds: Int, _ item: PrepPlanner.Item) -> some View {
        Button { book.move(item.id, to: day.date(seconds)) } label: {
            Text(Copy.text(key, clock(seconds))).monospacedDigit().frame(maxWidth: .infinity)
        }
        .buttonStyle(InkButtonStyle())
    }

    private func rivalry(_ rivals: PrepPlanner.Rivals) -> String {
        Copy.text(
            "prep.rivals", rivals.first.ahead.preparation.thing ?? "", place(rivals.first), place(rivals.second))
    }

    private func place(_ need: PrepPlanner.Need) -> String { Copy.text("prep.rivals.step", name(need.job), String(need.number)) }
}

/// Picks another time for one thing.
private struct PrepMoveSheet: View {
    let title: String
    @State var date: Date
    let earliest: Date
    let isMoved: Bool
    let move: (Date?) -> Void
    @Environment(\.dismiss) private var dismiss

    var body: some View {
        PlanSheet(title: Copy.text("prep.move"), done: { move(date); return true }) {
            Text(title).font(.title3)
            DatePicker(Copy.text("prep.time"), selection: $date, in: min(earliest, date)...).sketchCard()
            if isMoved {
                Button {
                    move(nil)
                    dismiss()
                } label: { Text(Copy.text("prep.suggested")).frame(maxWidth: .infinity) }
                    .buttonStyle(InkButtonStyle())
            }
        }
    }
}
