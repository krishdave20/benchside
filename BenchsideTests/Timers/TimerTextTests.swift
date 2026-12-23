import Foundation
import Testing
import UserNotifications

@testable import Benchside

@Suite struct TimerTextTests {
    private typealias F = TimerFixtures
    private let text = TimerText()

    private func requests(_ run: TimerRun) -> [AlertRequest] {
        run.upcomingAlerts(after: F.start).map { text.request(for: $0, run: run) }
    }

    @Test func aProgramReadsClearly() throws {
        let all = requests(try F.run())
        #expect(all.map(\.title) == [
            "Test: cycle 1 of 3", "Test: Step three", "Test: cycle 2 of 3", "Test: Step three",
            "Test: cycle 3 of 3", "Test: Step three", "Test: Step four", "Test: timed steps done",
        ])
        #expect(all[0].body == "Step two, 10\u{00A0}s.")
        #expect(all[6].body == "30\u{00A0}s.")
        #expect(all[7].body == "Step five. On hold until someone stops it.")
    }

    @Test func aHoldAsksForSomeone() throws {
        let hold = try #require(requests(try F.run(F.heldInTheMiddle)).first)
        #expect(hold.title == "Test: your turn")
        #expect(hold.body == "Step two. No set time, so it waits for you.")
    }

    @Test func namesAreOptional() throws {
        let run = try TimerRun(program: TimerProgram(stages: [
            .init(steps: [.init(duration: TimeSpan(5, .seconds)), .init(duration: TimeSpan(5, .seconds)), .init()], repeats: 1),
            .init(steps: [.init(duration: TimeSpan(5, .seconds))], repeats: 1),
        ]), start: F.start)
        #expect(requests(run).map(\.title) == ["Timer: next step", "Timer: your turn"])
        #expect(requests(run).last?.body == "No set time, so it waits for you.")
    }

    @Test func everyAlertHasItsOwnName() throws {
        let runs = [try F.run(), try F.run()]
        let ids = runs.flatMap(requests).map(\.id)
        #expect(Set(ids).count == ids.count)
        #expect(ids.allSatisfy { $0.hasPrefix(AlertRequest.prefix) })
        #expect(requests(runs[0]).map(\.id) == requests(runs[0]).map(\.id))
    }

    @Test func noticesHaveText() {
        let notices: [TimerBoard.Notice] = [
            .notificationsOff, .timersWithoutAlert(1), .timersWithoutAlert(2), .alertsFailed(1), .alertsFailed(3),
            .alertsLeftOut(1), .alertsLeftOut(36),
        ]
        for notice in notices {
            #expect(text.notice(notice).contains(" "))
            #expect(!text.notice(notice).contains("%"))
        }
        #expect(text.notice(.alertsLeftOut(36)).contains("36"))
        for notice in [TimerBoard.StorageNotice.notSaved, .unreadable(1), .unreadable(2)] {
            #expect(text.notice(notice).contains(" "))
        }
        #expect(text.clash("digest", nil) == "Digest and Timer end within a minute of each other.")
    }

    @Test func aRequestFiresAfterTheTimeLeft() throws {
        let alert = try #require(requests(try F.single(600)).first)
        let request = NotificationAlerts.request(for: alert, now: F.at(100))
        let trigger = try #require(request.trigger as? UNTimeIntervalNotificationTrigger)
        #expect(abs(trigger.timeInterval - 500) < 0.001)
        #expect(!trigger.repeats)
        #expect(request.identifier == alert.id)
        #expect(request.content.sound != nil)
        let late = NotificationAlerts.request(for: alert, now: F.at(700)).trigger as? UNTimeIntervalNotificationTrigger
        #expect((late?.timeInterval ?? 0) > 0)
    }
}
