import Foundation
import Testing

@testable import Benchside

@Suite struct WhyTests {
    private let step = ProtocolStep(name: "Step A", notes: "Note", why: "The reason")

    /// `OlderSavesTests` has whole protocols and runs from before there was a why.
    @Test func aStepFromBeforeHasNone() throws {
        let old = #"{"id":"6E1B0C52-0000-4000-8000-000000000001","name":"Step A","notes":"Note"}"#
        let read = try JSONDecoder().decode(ProtocolStep.self, from: Data(old.utf8))
        #expect(read.why == nil)
        #expect(read.notes == "Note")
    }

    @Test func itIsSavedWithTheStep() throws {
        #expect(try JSONDecoder().decode(ProtocolStep.self, from: JSONEncoder().encode(step)) == step)
        #expect(ProtocolStep(name: "Step A", why: "  ").why == nil)
    }

    @Test func theFormKeepsItAndCanClearIt() throws {
        var form = StepForm(step)
        #expect(form.why == "The reason")
        #expect(try form.step() == step)
        form.why = " "
        #expect(try form.step().why == nil)
    }

    @Test func itTravelsInAFile() throws {
        let back = try ProtocolFile.read(ProtocolFile.write(BenchProtocol(ProtocolContent(name: "Example", steps: [step]))))
        #expect(back.content.steps.map(\.why) == ["The reason"])
    }

    /// An older app refuses a field it does not know, so only a file that has one gets the new number.
    @Test func onlyAFileWithAWhyNeedsTheNewerVersion() throws {
        func version(_ step: ProtocolStep) throws -> JSONValue? {
            let file = try ProtocolFile.write(BenchProtocol(ProtocolContent(name: "Example", steps: [step])))
            guard case .object(let fields) = try JSONDecoder().decode(JSONValue.self, from: file) else { return nil }
            return fields["formatVersion"]
        }
        #expect(try version(step) == .number(2))
        #expect(try version(ProtocolStep(name: "Step A")) == .number(1))
    }

    @Test func aRunCarriesItAndChangingItIsAnEdit() throws {
        var run = try ProtocolRun(of: BenchProtocol(ProtocolContent(name: "Example", steps: [step])), at: ProtocolFixtures.start)
        #expect(run.current?.step.why == "The reason")
        let id = try #require(run.current?.id)
        try run.change(id, at: ProtocolFixtures.start) { $0.why = "A better reason" }
        #expect(run.hasEdits)
        #expect(run.editedContent.steps[0].why == "A better reason")
    }
}
