import SwiftUI

/// Several protocols on one timeline, with the waits overlapped and hands needed in one place at a
/// time. Everything shown is worked out again each minute and after each change.
struct DayPlanView: View {
    @Environment(DayBook.self) private var book
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @State private var sheet: Sheet?
    @State private var following: RunLink?
    @State private var offer: UndoOffer?
    private let text = PlanText()

    private enum Sheet: Identifiable {
        case pick, times(UUID), move(UUID)
        var id: String {
            switch self {
            case .pick: "pick"
            case .times(let id): "times \(id)"
            case .move(let id): "move \(id)"
            }
        }
    }

    var body: some View {
        TimelineView(.everyMinute) { moment in
            let day = book.day(at: moment.date)
            ScrollView {
                VStack(alignment: .leading, spacing: 22) {
                    if day.rows.isEmpty { empty } else { planned(day, book.prep(day, at: moment.date)) }
                    PlanExtras()
                }
                .frame(maxWidth: .infinity, alignment: .leading)
                .padding(20)
                .animation(reduceMotion ? nil : .snappy, value: day)
            }
        }
        .offersUndo($offer)
        .background { PageBackground() }
        .foregroundStyle(Look.ink)
        .navigationTitle(Copy.text("plan.title"))
        .onAppear { book.refresh() }
        .sheet(item: $sheet) { sheet in
            switch sheet {
            case .pick: PlanPicker()
            case .times(let id): StepTimesView(id: id)
            case .move(let id): MoveSheet(id: id)
            }
        }
        .fullScreenCover(item: $following) { FollowView(id: $0.id) }
    }

    @ViewBuilder private var empty: some View {
        Labware(kind: .clipboard, mood: .thinking).frame(height: 130).frame(maxWidth: .infinity)
        if book.choices.isEmpty {
            Text(Copy.text("plan.none")).font(.title3)
        } else {
            Text(Copy.text("plan.empty")).font(.title3)
            pick("plan.pick", isProminent: true)
        }
    }

    private func pick(_ words: String, isProminent: Bool) -> some View {
        Button { sheet = .pick } label: {
            Label(Copy.text(words), systemImage: "checklist").frame(maxWidth: .infinity)
        }
        .buttonStyle(InkButtonStyle(isProminent: isProminent))
    }

    // MARK: A day with something in it

    @ViewBuilder private func planned(_ day: DayBook.Day, _ prep: PrepPlanner.Plan) -> some View {
        if !day.plan.placed.isEmpty {
            VStack(alignment: .leading, spacing: 4) {
                Text(Copy.text("plan.ends", text.time(day.date(day.plan.end), on: day.start)))
                    .font(Look.title(.title2)).monospacedDigit()
                Text(Copy.text("plan.estimate")).font(.footnote).foregroundStyle(Look.faintInk)
                if let over = book.pastLeaving(day) {
                    ProblemLabel(text: Copy.text("plan.leave.over", text.minutes(over)))
                        .accessibilityLabel(Copy.text("plan.leave.over", text.spokenMinutes(over)))
                }
            }
            DayChart(day: day, prep: prep)
        }
        PlanMeetings(day: day)
        PrepCard(day: day, prep: prep, offer: $offer)
        ForEach(day.rows) { row in
            PlanRow(
                row: row, day: day,
                start: { following = (try? book.start(row.id)).flatMap { $0 }.map(RunLink.init) },
                setTimes: { sheet = .times(row.id) }, move: { sheet = .move(row.id) })
        }
        pick("plan.pick.change", isProminent: false)
        agenda(day)
        GapCards(day: day)
        PlanSettings(book: book)
    }

    @ViewBuilder private func agenda(_ day: DayBook.Day) -> some View {
        let groups = day.plan.handsOn
        if !groups.isEmpty {
            let names = Dictionary(uniqueKeysWithValues: day.rows.map { ($0.id, $0.name) })
            // Lunch goes in before the first thing that starts after it.
            let lunch = day.plan.lunch.map { lunch in (lunch, groups.firstIndex { $0[0].start >= lunch.lowerBound } ?? groups.count) }
            VStack(alignment: .leading, spacing: 16) {
                Text(Copy.text("plan.agenda")).font(Look.title(.title3)).accessibilityAddTraits(.isHeader)
                ForEach(0...groups.count, id: \.self) { index in
                    if let lunch, lunch.1 == index {
                        line(lunch.0.lowerBound, lunch.0.upperBound, Copy.text("plan.agenda.lunch"), nil, 0, day)
                    }
                    if index < groups.count, let first = groups[index].first, let last = groups[index].last {
                        line(first.start, last.end, names[first.job] ?? "", text.steps(groups[index]), first.overrun, day)
                    }
                }
            }
            .sketchCard()
        }
    }

    private func line(_ start: Int, _ end: Int, _ name: String, _ steps: String?, _ overrun: Int, _ day: DayBook.Day) -> some View {
        VStack(alignment: .leading, spacing: 4) {
            Text(text.range(start, end, in: day)).font(Look.number(.headline)).monospacedDigit().foregroundStyle(Look.accent)
            Text(name).font(Look.title(.headline))
            if let steps { Text(steps).foregroundStyle(Look.faintInk) }
            if overrun > 0 {
                ProblemLabel(text: Copy.text("plan.overrun", text.minutes(overrun)))
                    .accessibilityLabel(Copy.text("plan.overrun", text.spokenMinutes(overrun)))
            }
        }
        .accessibilityElement(children: .combine)
    }
}
