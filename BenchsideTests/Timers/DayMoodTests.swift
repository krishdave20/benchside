import Foundation
import Testing

@testable import Benchside

@Suite struct DayMoodTests {
    private let start = Date(timeIntervalSinceReferenceDate: 0)
    private func after(_ minutes: Double) -> Date { start.addingTimeInterval(minutes * 60) }
    private func timer(_ minutes: Double) throws -> TimerRun {
        try TimerRun(duration: TimeSpan(minutes, .minutes), start: start)
    }

    @Test func aLongWaitPutsHimToSleep() throws {
        let long = try timer(120)
        #expect(DayMood.mood(timers: [], lastSessionEnded: nil, at: start) == .calm)
        #expect(DayMood.mood(timers: [long], lastSessionEnded: nil, at: after(1)) == .asleep)
        #expect(DayMood.mood(timers: [long], lastSessionEnded: nil, at: after(80)) == .calm)
        #expect(DayMood.mood(timers: [long, try timer(10)], lastSessionEnded: nil, at: after(1)) == .calm, "One ends soon.")
        var paused = long
        paused.pause(at: after(1))
        #expect(DayMood.mood(timers: [paused], lastSessionEnded: nil, at: after(2)) == .calm)
    }

    @Test func aFinishIsGoodNewsForAWhile() throws {
        let done = try timer(10)
        #expect(DayMood.mood(timers: [done], lastSessionEnded: nil, at: after(12)) == .happy)
        #expect(DayMood.mood(timers: [done], lastSessionEnded: nil, at: after(30)) == .calm)
        #expect(DayMood.mood(timers: [], lastSessionEnded: start, at: after(5)) == .happy)
        #expect(DayMood.mood(timers: [], lastSessionEnded: start, at: after(11)) == .calm)
        #expect(DayMood.mood(timers: [try timer(300)], lastSessionEnded: start, at: after(5)) == .happy)
    }
}
