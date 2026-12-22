import Testing

@testable import Benchside

struct TimerClockTests {
    @Test(arguments: [
        (0.2, "0:01"), (59.0, "0:59"), (60.0, "1:00"), (60.001, "1:00"), (299.3, "5:00"),
        (3599.5, "1:00:00"), (3661.0, "1:01:01"), (90_000.0, "25:00:00"), (0.0, "0:00"),
    ])
    func readsLikeAClock(seconds: Double, expected: String) {
        #expect(TimerClock.text(TimeSpan(seconds, .seconds)) == expected)
    }
}
