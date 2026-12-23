import Foundation
import Testing

@testable import Benchside

@Suite struct ProtocolDraftTests {
    private func names(_ text: String) -> [String] { ProtocolDraft(text).steps.map(\.name) }

    @Test func eachLineIsAStep() {
        #expect(names("Step A\n\n  Step B  \r\nStep C\n") == ["Step A", "Step B", "Step C"])
        #expect(names(" \n\n").isEmpty)
    }

    @Test func listMarkersComeOff() {
        #expect(
            names("1. One\n2) Two\nStep 3: Three\n- Four\n* Five\n• Six\n- [ ] Seven\n- [x] Eight\n**Nine**")
                == ["One", "Two", "Three", "Four", "Five", "Six", "Seven", "Eight", "Nine"])
    }

    @Test func aNumberThatBelongsToTheStepStays() {
        let lines = ["1.5 mL into each tube", "10 tubes, labeled", "1: 10 mix", "-20 °C for 5 min", "Step 3"]
        #expect(names(lines.joined(separator: "\n")) == lines)
        #expect(ProtocolDraft("-20 °C for 5 min").steps[0].temperature == .read(Temperature(-20, .celsius)))
        #expect(ProtocolDraft("- 20 °C for 5 min").steps[0].temperature.isUnclear)
    }

    @Test func markdownHeadingsNameTheProtocolAndItsParts() {
        let draft = ProtocolDraft("# Example #\n\n## Part one\n1. Step A\n2. Step B\n---\n## Part two\n- Step C\n## Left over")
        #expect(draft.name == "Example")
        #expect(draft.steps.map(\.name) == ["Step A", "Step B", "Step C", "Left over"])
        #expect(draft.steps.map(\.notes) == ["Part one", "", "Part two", ""])
    }

    @Test func linesUnderAListItemAreItsNotes() {
        let draft = ProtocolDraft("1. Step A\n   - Note one\n   Note two\n2. Step B\nStep C\n  Step D")
        #expect(draft.steps.map(\.name) == ["Step A", "Step B", "Step C", "Step D"])
        #expect(draft.steps[0].notes == "Note one\nNote two")
    }

    @Test func clearNumbersReachTheStep() throws {
        let content = ProtocolDraft("Spin at 500 x g for 5 min at 4 °C\nMix").content(named: " Example ")
        #expect(content.name == "Example")
        #expect(content.steps[0].name == "Spin at 500 x g for 5 min at 4 °C")
        #expect(content.steps[0].timer == ProtocolFixtures.minutes(5))
        #expect(content.steps[0].temperature == Temperature(4, .celsius))
        #expect(content.steps[0].speed == .force(CentrifugalForce(500, .timesGravity)))
        #expect(content.steps[1].timer == nil)
        #expect(try BenchProtocol(content).version == 1)
    }

    @Test func unclearNumbersNeverDo() {
        let draft = ProtocolDraft("Wait 5-10 min\nLeave at 37\nMix")
        #expect(draft.unclearSteps == 2)
        #expect(draft.content(named: "Example").steps.allSatisfy { $0.timer == nil && $0.temperature == nil })
    }

    @Test func timesInTheNotesAreOnlyOffered() {
        let step = ProtocolDraft("1. Wait 5 min\n   - rest 5 min\n   - tap for 1 to 2 min").steps[0]
        #expect(step.notedWaits == [1, 2].map { StepWait(time: TimeSpan($0, .minutes)) })
        #expect(step.step.timer == ProtocolFixtures.minutes(5))
    }

    @Test func severalTimesBecomeOneTimerThatWaitsInBetween() throws {
        let draft = ProtocolDraft("Spin 1 min, then wash 3 x 5 min")
        let timer = try #require(draft.steps[0].step.timer)
        #expect(timer.waits == [StepWait(time: TimeSpan(1, .minutes)), StepWait(time: TimeSpan(5, .minutes), count: 3)])
        #expect(draft.content(named: "Example").steps[0].problem == nil)
    }
}
