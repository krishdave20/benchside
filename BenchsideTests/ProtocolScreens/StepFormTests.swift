import Foundation
import Testing

@testable import Benchside

@Suite struct StepFormTests {
    private let us = Locale(identifier: "en_US")

    private func form(_ change: (inout StepForm) -> Void) -> StepForm {
        var form = StepForm()
        form.name = "Step A"
        change(&form)
        return form
    }

    private func problem(_ change: (inout StepForm) -> Void) -> StepForm.Problem? {
        do {
            _ = try form(change).step(locale: us)
            return nil
        } catch { return error }
    }

    @Test func aStepComesBackTheSame() throws {
        let steps = [
            ProtocolStep(name: "Step A"),
            ProtocolStep(
                name: "Step B", notes: "Note", timer: ProtocolFixtures.minutes(90), temperature: Temperature(-20, .celsius),
                speed: .force(CentrifugalForce(12_000, .timesGravity))),
            ProtocolStep(name: "Step C", timer: ProtocolFixtures.minutes(0.5), speed: .rpm(RotationalSpeed(1200, .rpm))),
            ProtocolStep(name: "Step D", timer: TimerProgram(stages: [.init(steps: [.init(duration: TimeSpan(5, .seconds))], repeats: 3)])),
        ]
        for locale in [us, Locale(identifier: "de_DE")] {
            for step in steps { #expect(try StepForm(step, locale: locale).step(locale: locale) == step) }
        }
    }

    @Test func timesOpenInTheUnitThatReadsBest() {
        let form = StepForm(ProtocolStep(name: "Step A", timer: ProtocolFixtures.minutes(90)), locale: us)
        #expect(form.time == "90")
        #expect(form.timeUnit == .minutes)
    }

    @Test func emptyFieldsAreLeftOut() throws {
        let step = try form { $0.time = " " }.step(locale: us)
        #expect(step.timer == nil && step.temperature == nil && step.speed == nil)
    }

    @Test func minusSignsWork() throws {
        for text in ["-20", "−20", " -20 "] {
            #expect(try form { $0.temperature = text }.step(locale: us).temperature == Temperature(-20, .celsius))
        }
    }

    @Test func aBadNumberIsNamed() {
        #expect(problem { $0.name = " " } == .noName)
        for text in ["0", "-5", "5 min", "1:30"] { #expect(problem { $0.time = text } == .time, "\(text)") }
        for text in ["-", "--4", "-300", "4-8"] { #expect(problem { $0.temperature = text } == .temperature, "\(text)") }
        for text in ["0", "-1", "fast"] { #expect(problem { $0.speed = text } == .speed, "\(text)") }
    }

    /// 500 rpm and 500 × g are different spins.
    @Test func theUnitDecidesWhatTheNumberMeans() throws {
        #expect(try form { $0.speed = "500"; $0.speedUnit = .rpm }.step(locale: us).speed == .rpm(RotationalSpeed(500, .rpm)))
        #expect(try form { $0.speed = "500" }.step(locale: us).speed == .force(CentrifugalForce(500, .timesGravity)))
    }

    // MARK: Several timers

    @Test func moreTimersCanBeAddedAndTakenOut() throws {
        let (one, two) = (StepWait(time: TimeSpan(1, .minutes)), StepWait(time: TimeSpan(5, .minutes), count: 3))
        var form = form { $0.time = "1" }
        #expect(form.waits == nil)
        form.add(two, locale: us)
        #expect(form.waits == [one, two])
        #expect(try form.step(locale: us).timer?.waits == [one, two])
        form.set([one], locale: us)
        #expect(form.program == nil && form.time == "1" && form.timeUnit == .minutes)
        form.set([], locale: us)
        #expect(try form.step(locale: us).timer == nil)
    }

    @Test func oneTimerComesBackTheSame() {
        for wait in [StepWait(time: TimeSpan(90, .seconds)), StepWait(time: TimeSpan(2, .hours), count: 3)] {
            #expect(WaitForm(wait, locale: us).wait(locale: us) == wait)
        }
        var form = WaitForm()
        #expect(form.wait(locale: us) == nil)
        for text in ["0", "-1", "1:30", "five"] {
            form.time = text
            #expect(form.wait(locale: us) == nil)
        }
    }

    @Test func theFormKeepsWhatToGetReady() throws {
        var step = ProtocolStep(name: "Keep on ice")
        #expect(StepForm(step, locale: us).toGetReady(locale: us).map(\.kind) == [.ice])
        #expect(try StepForm(step, locale: us).step(locale: us).ready == nil)
        step.ready = []
        #expect(try StepForm(step, locale: us).step(locale: us) == step)
    }
}
