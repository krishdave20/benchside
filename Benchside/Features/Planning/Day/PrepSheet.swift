import SwiftUI

/// What one line asks to get ready, and by when. Each thing is a suggestion to take, move or drop.
struct PrepSheet: View {
    /// `PrepPlanner.Need.id`
    let ids: [String]
    @Environment(DayBook.self) private var book
    @State private var offer: UndoOffer?
    @State private var moving: Moving?
    private let text = PlanText()
    private let words = ReadyText()

    private struct Moving: Identifiable {
        let id: PrepPlanner.Need.ID
        let title: String
        let date: Date
        let isMoved: Bool
    }

    var body: some View {
        TimelineView(.everyMinute) { moment in
            let day = book.day(at: moment.date)
            let prep = book.prep(day, at: moment.date)
            let items = prep.groups.flatMap(\.self).filter { ids.contains($0.id) }
            let untimed = prep.untimed.filter { ids.contains($0.id) }
            PlanSheet(title: Copy.text("protocol.ready.title")) {
                ForEach(items) { item in
                    VStack(alignment: .leading, spacing: 10) {
                        time(item, day)
                        line(item.need, at: item.at, day)
                        notes(item, day)
                    }
                    .sketchCard()
                }
                ForEach(untimed) { need in
                    VStack(alignment: .leading, spacing: 10) {
                        Text(Copy.text("prep.now")).font(.headline).foregroundStyle(Look.accent)
                        line(need, at: nil, day)
                    }
                    .sketchCard()
                }
                ForEach(prep.rivals.filter { ids.contains($0.first.id) || ids.contains($0.second.id) }, id: \.self) {
                    ProblemLabel(text: rivalry($0, day))
                }
                Text(Copy.text("prep.scope")).font(.footnote).foregroundStyle(Look.faintInk)
            }
            .sheet(item: $moving) { moving in
                PrepMoveSheet(title: moving.title, date: moving.date, earliest: day.start, isMoved: moving.isMoved) {
                    book.move(prep: moving.id, to: $0)
                }
            }
        }
        .offersUndo($offer)
    }

    // MARK: When

    private func time(_ item: PrepPlanner.Item, _ day: DayBook.Day) -> some View {
        let isNow = day.date(item.at).timeIntervalSince(day.start) < 60 && day.start <= .now
        let words = isNow ? Copy.text("prep.now") : Copy.text(item.need.moved == nil ? "prep.by" : "prep.at", clock(item.at, day))
        return Text(words).font(Look.number(.headline)).monospacedDigit().foregroundStyle(Look.accent)
    }

    private func clock(_ seconds: Int, _ day: DayBook.Day) -> String { text.time(day.date(seconds), on: day.start) }

    // MARK: What

    private func line(_ need: PrepPlanner.Need, at seconds: Int?, _ day: DayBook.Day) -> some View {
        let screen = words.line(need.ahead.preparation, need.ahead.step, number: need.number)
        return HStack(alignment: .top, spacing: 8) {
            VStack(alignment: .leading, spacing: 2) {
                Label(screen, systemImage: words.symbol(need.ahead.preparation.kind))
                    .accessibilityLabel(words.line(need.ahead.preparation, need.ahead.step, number: need.number, spoken: true))
                Text(day.name(need.job) ?? "").font(.subheadline).foregroundStyle(Look.faintInk)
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

    // MARK: What is odd about it

    @ViewBuilder private func notes(_ item: PrepPlanner.Item, _ day: DayBook.Day) -> some View {
        if let clash = item.clash {
            VStack(alignment: .leading, spacing: 10) {
                ProblemLabel(text: inTheWay(clash.what))
                if let before = clash.before { choice("prep.before", before, item, day) }
                choice("prep.during", clash.during, item, day)
                choice("prep.after", clash.after, item, day)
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

    private func choice(_ key: String, _ seconds: Int, _ item: PrepPlanner.Item, _ day: DayBook.Day) -> some View {
        Button { book.move(prep: item.id, to: day.date(seconds)) } label: {
            Text(Copy.text(key, clock(seconds, day))).monospacedDigit().frame(maxWidth: .infinity)
        }
        .buttonStyle(InkButtonStyle())
    }

    private func rivalry(_ rivals: PrepPlanner.Rivals, _ day: DayBook.Day) -> String {
        Copy.text(
            "prep.rivals", rivals.first.ahead.preparation.thing ?? "", place(rivals.first, day), place(rivals.second, day))
    }

    private func place(_ need: PrepPlanner.Need, _ day: DayBook.Day) -> String { Copy.text("prep.rivals.step", day.name(need.job) ?? "", String(need.number)) }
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
