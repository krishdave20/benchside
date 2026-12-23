import SwiftUI

/// How long someone has been talking. It has no clock in it, like `TimerRun`.
struct PracticeClock: Hashable {
    var startedAt: Date
    /// Nil if no length was set.
    var target: TimeInterval?

    func elapsed(at date: Date) -> TimeInterval { max(0, date.timeIntervalSince(startedAt)).rounded(.down) }

    /// Nil until the target has passed, or without one.
    func over(at date: Date) -> TimeInterval? {
        guard let target, elapsed(at: date) > target else { return nil }
        return elapsed(at: date) - target
    }

    /// "4:05"
    static func digits(_ seconds: TimeInterval) -> String {
        let seconds = Int(seconds)
        return "\(seconds / 60):\(seconds % 60 < 10 ? "0" : "")\(seconds % 60)"
    }
}

/// The talking points one at a time, with a clock.
struct PracticeView: View {
    let id: LabMeeting.ID
    @State private var index = 0
    @State private var startedAt = Date.now
    @Environment(MyWeek.self) private var week

    var body: some View {
        let points = week.meeting(id)?.ordered ?? []
        let clock = PracticeClock(startedAt: startedAt, target: week.meeting(id)?.targetMinutes.map { Double($0) * 60 })
        OneAtATime(title: Copy.text("week.practice"), count: points.count, index: $index) { index in
            VStack(alignment: .leading, spacing: 14) {
                Text(MyWeekText(mentor: week.mentor).section(points[index].section))
                    .font(.title3.weight(.semibold))
                    .foregroundStyle(Look.faintInk)
                Text(points[index].words).font(Look.title(.largeTitle))
            }
            .accessibilityElement(children: .combine)
        } extra: { _ in
            HStack {
                TimelineView(.periodic(from: startedAt, by: 1)) { face(clock, at: $0.date) }
                Spacer()
                Button(Copy.text("week.practice.again")) {
                    startedAt = .now
                    index = 0
                }
                .buttonStyle(InkButtonStyle())
            }
        }
        .onAppear { startedAt = .now }
    }

    private func face(_ clock: PracticeClock, at date: Date) -> some View {
        let quantities = QuantityText()
        func spoken(_ seconds: TimeInterval) -> String { quantities.spoken(.time(TimeSpan(seconds, .seconds)), field: .elapsedTime) }
        let elapsed = clock.elapsed(at: date)
        return VStack(alignment: .leading, spacing: 2) {
            Text(PracticeClock.digits(elapsed)).font(Look.number(.largeTitle))
            if let over = clock.over(at: date) {
                Label(Copy.text("week.practice.over", PracticeClock.digits(over)), systemImage: "exclamationmark.circle").font(.headline)
            } else if let target = clock.target {
                Text(Copy.text("week.practice.of", PracticeClock.digits(target))).font(.headline)
            }
        }
        .monospacedDigit()
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(
            clock.over(at: date).map { "\(spoken(elapsed)). \(Copy.text("week.practice.over", spoken($0)))" } ?? spoken(elapsed))
    }
}
