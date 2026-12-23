import Foundation
import Testing

@testable import Benchside

@Suite struct ProtocolWordsTests {
    private let text = ProtocolText(quantities: QuantityText(locale: Locale(identifier: "en_US")))

    @Test func aStepShowsItsNumbersWithUnits() {
        let step = ProtocolStep(
            name: "Step A", notes: "Note", timer: ProtocolFixtures.minutes(90), temperature: Temperature(4, .celsius),
            speed: .force(CentrifugalForce(12_000, .timesGravity)))
        #expect(text.facts(step).map(\.screen) == ["1\u{A0}h 30\u{A0}min", "4\u{A0}°C", "12,000\u{A0}× g"])
        let spoken = text.spoken(step, number: 2)
        #expect(spoken.hasPrefix("Step 2, Step A, 1 hour 30 minutes, 4 degrees"))
        #expect(!spoken.contains("°"))
    }

    @Test func aProgramSaysHowManyParts() {
        let part = TimerProgram.Step(duration: TimeSpan(5, .seconds))
        let program = TimerProgram(stages: [.init(steps: [part, part], repeats: 3), .init(steps: [part], repeats: 1)])
        #expect(text.timer(program).screen == "Program, 3 parts")
    }

    @Test func copiesAreNumbered() {
        #expect((1...2).map(text.copyName(of: "Example")) == ["Example copy", "Example copy 2"])
        #expect([0, 1, 2].map(text.stepCount) == ["No steps yet", "1 step", "2 steps"])
    }

    @Test func severalTimersAreSaidInOrder() {
        let waits = [StepWait(time: TimeSpan(1, .minutes)), StepWait(time: TimeSpan(5, .minutes), count: 3)]
        let fact = TimerProgram.waits(waits).map(text.timer)
        #expect(fact?.screen == "1\u{A0}min, then 3 × 5\u{A0}min")
        #expect(fact?.spoken == "1 minute, then 3 times 5 minutes")
        #expect(text.timedSteps(2, of: 3) == "2 of 3 steps with a timer")
    }
}
