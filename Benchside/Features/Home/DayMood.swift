import SwiftUI

/// How the day looks from a flask: asleep on a long incubation, thrilled for a while after something
/// finished. No clock in here, so tests choose the time.
enum DayMood {
    /// This app's own choices.
    static let longWait: TimeInterval = 45 * 60
    static let afterglow: TimeInterval = 10 * 60

    static func mood(timers: [TimerRun], lastSessionEnded: Date?, at now: Date) -> Labware.Mood {
        let finishes = timers.filter { $0.phase(at: now) == .finished }.compactMap { $0.estimatedFinish(at: now) }
        if (finishes + [lastSessionEnded].compactMap(\.self)).contains(where: { (0...afterglow).contains(now.timeIntervalSince($0)) }) {
            return .happy
        }
        let running = timers.filter { $0.phase(at: now) == .running }
        guard !running.isEmpty else { return .calm }
        // A timer that waits for someone part way has no finish, so nobody sleeps through that one.
        let isLong = running.allSatisfy { run in run.estimatedFinish(at: now).map { $0.timeIntervalSince(now) > longWait } ?? false }
        return isLong ? .asleep : .calm
    }
}

/// Erlen on the Bench screen. Listening and talking come before the mood of the day, and he holds still
/// while there is an answer or a number to read.
struct FlaskOfTheDay: View {
    let flow: VoiceFlow
    var height: CGFloat = 150
    @State private var cheers = 0
    @Environment(TimerBoard.self) private var board
    @Environment(SessionLog.self) private var log

    private var isReading: Bool {
        if flow.activity == .speaking { return true }
        return if case .idle = flow.conversation.phase { false } else { true }
    }

    var body: some View {
        // Twice a minute is enough for a mood.
        TimelineView(.periodic(from: .now, by: 30)) { clock in
            let mood = flow.mood == .calm && !isReading
                ? DayMood.mood(timers: board.timers.runs, lastSessionEnded: log.past.compactMap(\.endedAt).max(), at: clock.date)
                : flow.mood
            Labware(kind: .flask, mood: mood, isStill: isReading)
                .onChange(of: mood) { _, new in if new == .happy, !isReading { cheers += 1 } }
        }
        .frame(height: height)
        .hops(on: cheers)
    }
}
