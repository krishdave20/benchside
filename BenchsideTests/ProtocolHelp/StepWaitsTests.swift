import Foundation
import Testing

@testable import Benchside

/// Made-up lines, checked by hand. None of them is from a real protocol.
@Suite struct StepWaitsTests {
    private static func offers(_ text: String, timer: TimerProgram? = nil) -> [TimerProgram] {
        StepWaits.offers(for: ProtocolStep(name: "Tea", notes: text, timer: timer))
    }

    private static func minutes(_ values: Double...) -> [TimerProgram] { values.map { .single(TimeSpan($0, .minutes)) } }

    @Test(arguments: [
        ("Let the tea stand for 5 minutes.", minutes(5)),
        ("Wait 1 h 30 min.", minutes(90)),
        ("Leave it for half an hour.", minutes(30)),
        ("Warm it for 20 minutes, then cool for 10 minutes.", minutes(20, 10)),
        ("Do not stir, wait 5 min.", minutes(5)),
        ("Run the tap for at least 5 minutes before work.", minutes(5)),
        // Both ends, and never one of them.
        ("Steep for 20 to 30 min.", minutes(20, 30)),
        ("Steep for 20-30 min.", minutes(20, 30)),
        ("Steep for between 20 and 30 min.", minutes(20, 30)),
        ("Steep for 30 seconds to 2 minutes.", minutes(0.5, 2)),
        ("Steep for 24, 48 or 72 hours.", minutes(1440, 2880, 4320)),
        // The number in brackets is about something else.
        ("Steep for 3 to 5 min (no more than 15).", minutes(3, 5)),
        // It may be five minutes for all three.
        ("Rinse 3 times for 5 minutes.", minutes(5)),
    ])
    func findsWaits(text: String, expected: [TimerProgram]) { #expect(Self.offers(text) == expected) }

    @Test(arguments: ["Rinse 3 x 5 min.", "Rinse 3 times, 5 min each.", "3 changes of 5 minutes."])
    func repeatsThatAreClear(text: String) throws {
        let program = try #require(TimerProgram.waits([StepWait(time: TimeSpan(5, .minutes), count: 3)]))
        #expect(Self.offers(text) == [program])
    }

    @Test(arguments: [
        "Drink it within 15 min.", "Stir every 20 min.", "Keep it warm for no more than 15 min.", "Wait up to 90 minutes.",
        "The color lasts 30 seconds.", "Do not steep longer than 5 minutes.", "Never leave it for 10 minutes.",
        "It cools by 5 °C per minute.", "Pour at 1 mL/min.", "Use a 7- to 14-day-old plant.", "Stir over 5 to 10 minutes.",
        "Look again 2 days later.", "Boiled 10 minutes ago.", "Boil the kettle 24 hours before.", "Taste it at 0, 2 and 4 h.",
        "30 minutes per cup.", "90 minutes in total.", "Use 5-min intervals.", "Grow it with 16 hours light.",
        "Steep green tea for 2 minutes instead.", "Wait 1/2 h.", "Wait 1,5 h.", "See step 3-5 min.", "Wait 5 ± 1 min.",
        "Blink for 2 seconds.", "Dry it for 2 to 4 weeks.", "Steep for 30 to 20 min.", "Use the overnight tea.",
        "After 10 minutes, look at it.", "Takes 10 minutes.", "Add 5 m of string.",
    ])
    func leavesTheRestAlone(text: String) {
        #expect(Self.offers(text).isEmpty)
        #expect(!StepWaits.hasOpenTime(ProtocolStep(name: "Tea", notes: text)))
    }

    @Test func overnightIsForThePersonToType() {
        let overnight = ProtocolStep(name: "Tea", notes: "Leave it overnight.")
        #expect(StepWaits.hasOpenTime(overnight) && StepWaits.offers(for: overnight).isEmpty)
        let either = ProtocolStep(name: "Tea", notes: "Leave it for 3 hours to overnight.")
        #expect(StepWaits.hasOpenTime(either) && StepWaits.offers(for: either) == Self.minutes(180))
    }

    @Test func theSavedTimerIsNotOfferedTwice() {
        let saved = Self.minutes(5)[0]
        #expect(Self.offers("Steep for 5 min.", timer: saved).isEmpty)
        #expect(Self.offers("Steep for 5 min, then cool for 10 min.", timer: saved) == Self.minutes(10))
        #expect(Self.offers("Steep for 5 min. Stir. Steep for 5 min.") == Self.minutes(5))
    }

    // MARK: Cycles

    private static func step(_ degrees: Double, _ seconds: Double) -> TimerProgram.Step {
        TimerProgram.Step(temperature: Temperature(degrees, .celsius), duration: TimeSpan(seconds, .seconds))
    }

    @Test func readsAWholeProgram() {
        let warmAndCool = TimerProgram.Stage(steps: [Self.step(40, 60), Self.step(20, 30)], repeats: 6)
        #expect(Self.offers("Run 6 cycles of 40 °C for 1 min and 20 °C for 30 s.") == [TimerProgram(stages: [warmAndCool])])
        let first = TimerProgram.Stage(steps: [Self.step(50, 120)], repeats: 1)
        #expect(Self.offers("50 °C for 2 min, then 6 cycles of 40 °C for 1 min and 20 °C for 30 s.") == [TimerProgram(stages: [first, warmAndCool])])
    }

    @Test(arguments: [
        "Run 6 cycles of 40 °C for 1 to 2 min and 20 °C for 30 s.", "Run 6 cycles of 40 °C for 1 min per cup.",
        "Run 6 to 8 cycles of 40 °C for 1 min and 20 °C for 30 s.", "Run 6 cycles of 40 °C and 20 °C for 30 s.",
        "Run 6 cycles of 40 °C for 1 min, then cool slowly.", "6 cycles of 30 seconds on and 30 seconds off.",
        "50 °C for 2 min. Then 6 cycles of 40 °C for 1 min.",
    ])
    func halfAProgramIsNone(text: String) { #expect(Self.offers(text).isEmpty) }
}
