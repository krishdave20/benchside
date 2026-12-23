import SwiftUI

/// Several protocols on one timeline, with the waits overlapped and hands needed in one place at a
/// time. Everything shown is worked out again each minute and after each change.
struct DayPlanView: View {
    @Environment(DayBook.self) private var book
    @Environment(LeavingBook.self) private var leavingBook
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @State private var sheet: Sheet?
    @State private var following: RunLink?
    private let text = PlanText()

    private enum Sheet: Identifiable {
        case pick, times(UUID), move(UUID), leaving
        var id: String {
            switch self {
            case .pick: "pick"
            case .times(let id): "times \(id)"
            case .move(let id): "move \(id)"
            case .leaving: "leaving"
            }
        }
    }

    var body: some View {
        TimelineView(.everyMinute) { moment in
            let day = book.day(at: moment.date)
            ScrollView {
                VStack(alignment: .leading, spacing: 22) {
                    if day.rows.isEmpty { empty } else { planned(day) }
                    leaving
                }
                .frame(maxWidth: .infinity, alignment: .leading)
                .padding(20)
                .animation(reduceMotion ? nil : .snappy, value: day)
            }
        }
        .background { PageBackground() }
        .foregroundStyle(Look.ink)
        .navigationTitle(Copy.text("plan.title"))
        .onAppear { book.refresh() }
        .sheet(item: $sheet) { sheet in
            switch sheet {
            case .pick: PlanPicker()
            case .times(let id): StepTimesView(id: id)
            case .move(let id): MoveSheet(id: id)
            case .leaving: LeavingEditor()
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

    /// The way to the person's own list, whether or not anything is planned.
    private var leaving: some View {
        let count = leavingBook.list.items.count
        let words = switch count {
        case 0: Copy.text("leave.count.none")
        case 1: Copy.text("leave.count.one", "1")
        default: Copy.text("leave.count.other", String(count))
        }
        return Button { sheet = .leaving } label: {
            HStack {
                VStack(alignment: .leading, spacing: 2) {
                    Text(Copy.text("leave.title")).font(Look.title(.headline))
                    Text(words).font(.subheadline).foregroundStyle(Look.faintInk)
                }
                Spacer(minLength: 12)
                Image(systemName: "chevron.forward").foregroundStyle(Look.faintInk).accessibilityHidden(true)
            }
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .sketchCard()
    }

    // MARK: A day with something in it

    @ViewBuilder private func planned(_ day: DayBook.Day) -> some View {
        if !day.plan.placed.isEmpty {
            VStack(alignment: .leading, spacing: 4) {
                Text(Copy.text("plan.ends", text.time(day.date(day.plan.end), on: day.start)))
                    .font(Look.title(.title2)).monospacedDigit()
                Text(Copy.text("plan.estimate")).font(.footnote).foregroundStyle(Look.faintInk)
            }
            DayChart(day: day)
        }
        PlanMeetings(day: day)
        ForEach(day.rows) { row in
            PlanRow(
                row: row, day: day,
                start: { following = (try? book.start(row.id)).flatMap { $0 }.map(RunLink.init) },
                setTimes: { sheet = .times(row.id) }, move: { sheet = .move(row.id) })
        }
        pick("plan.pick.change", isProminent: false)
        agenda(day)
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

/// When the day starts, and lunch.
private struct PlanSettings: View {
    let book: DayBook

    var body: some View {
        VStack(alignment: .leading, spacing: 14) {
            DatePicker(Copy.text("plan.start"), selection: start, in: Calendar.current.startOfDay(for: .now)...)
            Toggle(Copy.text("plan.lunch"), isOn: hasLunch)
            if let lunch = book.plan.lunch {
                DatePicker(Copy.text("plan.lunch.at"), selection: lunchTime(lunch), displayedComponents: .hourAndMinute)
                Stepper(value: length(lunch), in: 10...120, step: 5) {
                    HStack {
                        Text(Copy.text("plan.lunch.length"))
                        Spacer()
                        Text(Copy.text("plan.minutes", String(lunch.minutes))).font(Look.number(.body)).monospacedDigit()
                            .accessibilityLabel(PlanText().spokenMinutes(lunch.minutes * 60))
                    }
                }
            }
        }
        .sketchCard()
    }

    private var start: Binding<Date> { Binding { book.plan.startsAt } set: { new in book.change { $0.startsAt = new } } }

    private var hasLunch: Binding<Bool> {
        Binding { book.plan.lunch != nil } set: { isOn in
            book.change { $0.lunch = isOn ? DayPlan(startsAt: .now).lunch : nil }
        }
    }

    private func lunchTime(_ lunch: DayPlan.Lunch) -> Binding<Date> {
        let calendar = Calendar.current
        return Binding {
            calendar.date(bySettingHour: lunch.start / 60, minute: lunch.start % 60, second: 0, of: book.plan.startsAt) ?? book.plan.startsAt
        } set: { new in
            let parts = calendar.dateComponents([.hour, .minute], from: new)
            book.change { $0.lunch?.start = (parts.hour ?? 0) * 60 + (parts.minute ?? 0) }
        }
    }

    private func length(_ lunch: DayPlan.Lunch) -> Binding<Int> {
        Binding { lunch.minutes } set: { new in book.change { $0.lunch?.minutes = new } }
    }
}
