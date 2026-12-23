import Foundation
import Testing

@testable import Benchside

/// The names that alerts really have, so a change to one of them shows up here.
struct AlertTapTests {
    @Test func aTimerAlertNamesItsTimer() throws {
        let run = try TimerFixtures.single(60)
        let alert = try #require(AlertPlan(runs: [run], after: TimerFixtures.start, limit: 10).scheduled.first)
        let name = NotificationAlerts.request(for: TimerText().request(for: alert, run: run), now: TimerFixtures.start).identifier
        #expect(AlertTap(notification: name) == .timer(run.id))
    }

    @Test func remindersAndThawingAreKnown() throws {
        var list = ReminderList()
        let isKept = list.put(PlannedReminder(words: "Take the plates out", at: TimerFixtures.at(60)))
        #expect(isKept)
        let alert = try #require(list.alerts(after: TimerFixtures.start).first)
        #expect(AlertTap(notification: NotificationAlerts.request(for: alert, now: TimerFixtures.start).identifier) == .reminder)
        #expect(AlertTap(notification: "thaw.reminder") == .thaw)
        for name in ["", "timer", "timer.nothing.1", "other"] { #expect(AlertTap(notification: name) == nil, "\(name)") }
    }
}
