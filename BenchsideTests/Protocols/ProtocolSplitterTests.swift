import Foundation
import Testing

@testable import Benchside

/// The shapes that real protocols are pasted in, with made-up text.
@Suite struct ProtocolSplitterTests {
    private func names(_ text: String) -> [String] { ProtocolDraft(text).steps.map(\.name) }
    private func labels(_ text: String) -> [String?] { ProtocolDraft(text).steps.map(\.label) }

    @Test func wrappedNumberedStepsAreJoined() {
        #expect(
            names("1. Tap the tube until it\nlooks even, then wait for\n5 min.\n2. Label the tubes\n   and the rack\n3. Mix")
                == ["Tap the tube until it looks even, then wait for 5 min.", "Label the tubes and the rack", "Mix"])
        #expect(ProtocolDraft("1. Leave it alone for\n5 min\n2. Mix").steps[0].step.timer == ProtocolFixtures.minutes(5))
    }

    @Test func letteredStepsAreSteps() {
        let text = "1. Get the rack\n   a. Label the tubes\n   b. Wait 5 min\n      i. Tap\n      ii. Mix\n   c. Look\n2. Clean up"
        #expect(names(text) == ["Get the rack", "Label the tubes", "Wait 5 min", "Tap", "Mix", "Look", "Clean up"])
        #expect(labels(text) == ["1", "1a", "1b", "1bi", "1bii", "1c", "2"])
        #expect(names("A) Mix\nB) Wait") == ["Mix", "Wait"])
        #expect(names("(i) Mix\n(ii) Wait") == ["Mix", "Wait"])
    }

    @Test func aStepThatOnlyIntroducesOthersIsTheirNote() {
        let draft = ProtocolDraft("1. For each tube:\na. Mix\nb. Tap\n2. Wait 5 min:\na. Mix\nb. Tap")
        #expect(draft.steps.map(\.name) == ["Mix", "Tap", "Wait 5 min:", "Mix", "Tap"])
        #expect(draft.steps.map(\.notes) == ["For each tube:", "", "", "", ""])
    }

    @Test func aLetterThatIsNotInAListStays() {
        #expect(names("E. coli tubes go left\nMix") == ["E. coli tubes go left", "Mix"])
        #expect(names("1. Label the tubes with\nE. coli\n2. Mix") == ["Label the tubes with E. coli", "Mix"])
        #expect(names("a. Mix") == ["a. Mix"])
    }

    @Test func numbersWithPointsAreStepsOnlyInOrder() {
        let text = "1. Start\n1.1 Mix\n1.2 Tap\n2. Go on\n2.1 Wait 5 min\n2.5 mL into each tube"
        #expect(names(text) == ["Start", "Mix", "Tap", "Go on", "Wait 5 min", "2.5 mL into each tube"])
        #expect(labels(text) == ["1", "1.1", "1.2", "2", "2.1", nil])
        #expect(names("1. Mix\n1.1 mL into each tube") == ["Mix", "1.1 mL into each tube"])
    }

    @Test func plainHeadingsBecomeNotes() {
        let draft = ProtocolDraft("Example protocol\n\nPROCEDURE\n1. Mix\n\nDay 2 - Clean up\n2. Tap\nLast part:\n3. Look")
        #expect(draft.name == "Example protocol")
        #expect(draft.steps.map(\.name) == ["Mix", "Tap", "Look"])
        #expect(draft.steps.map(\.notes) == ["PROCEDURE", "Day 2 - Clean up", "Last part:"])
        #expect(names("Day 1: wait 5 min\nMix") == ["Day 1: wait 5 min", "Mix"])
        #expect(names("Mix DNA\nTap") == ["Mix DNA", "Tap"])
    }

    // MARK: Tables

    @Test func aNumberedTableIsTheSteps() {
        let draft = ProtocolDraft("Step\tWhat\tTime (min)\n1\tMix\t5\n2\tTap the tube\t10")
        #expect(draft.steps.map(\.name) == ["Mix | Time (min): 5", "Tap the tube | Time (min): 10"])
        #expect(draft.steps[0].notes == "Step | What | Time (min)")
        #expect(draft.steps.map(\.label) == ["1", "2"])
    }

    @Test func aTableUnderAStepIsItsNote() {
        let draft = ProtocolDraft("1. Fill the tubes\nTube\tLabel\n1\tred\n2\tblue\n2. Mix")
        #expect(draft.steps.map(\.name) == ["Fill the tubes", "Mix"])
        #expect(draft.steps[0].notes == "Tube | Label\n1 | red\n2 | blue")
    }

    @Test func aTableOnItsOwnIsStepsToo() {
        #expect(names("Mix\t5 min\nTap\t1 min") == ["Mix | 5 min", "Tap | 1 min"])
        #expect(names("| Do | Time |\n|---|---|\n| Mix | 5 min |") == ["Do | Time", "Mix | 5 min"])
        #expect(names("Mix\tfor 5 min\nTap") == ["Mix for 5 min", "Tap"])
        #expect(names("1.\tMix\n2.\tTap") == ["Mix", "Tap"])
    }

    // MARK: Materials

    private static let withMaterials = "Example\n\nMaterials:\n- tubes\n- a rack\n\nEquipment\npen\n\nProcedure\n1. Label the tubes\n2. Wait 5 min"

    @Test func materialsBecomeNotes() {
        let draft = ProtocolDraft(Self.withMaterials)
        #expect(draft.name == "Example")
        #expect(draft.steps.map(\.name) == ["Label the tubes", "Wait 5 min"])
        #expect(draft.content(named: "Example").notes == "Materials:\ntubes\na rack\nEquipment\npen")
    }

    @Test func materialsCanBeStepsAndGoBack() {
        let first = ProtocolDraft(Self.withMaterials)
        var draft = first
        draft.makeMaterialsSteps()
        #expect(draft.steps.map(\.name) == ["tubes", "a rack", "Equipment", "pen", "Label the tubes", "Wait 5 min"])
        #expect(draft.steps[0].notes == "Materials:")
        #expect(draft.content(named: "Example").notes.isEmpty)
        draft.makeMaterialsNotes()
        #expect(draft == first)
        draft.makeMaterialsSteps()
        draft.steps.removeFirst(4)
        draft.makeMaterialsNotes()
        #expect(draft.materials == nil)
    }

    @Test func whereTheMaterialsEndMustBeClear() {
        #expect(ProtocolDraft("Materials\ntubes\nrack\n\nLabel the tubes\nMix").steps.map(\.name) == ["Label the tubes", "Mix"])
        #expect(ProtocolDraft("Reagents:\n1. tubes\n2. rack\n1. Mix\n2. Tap").steps.map(\.name) == ["Mix", "Tap"])
        // Nothing says where the steps begin, so all of it is steps.
        #expect(ProtocolDraft("Materials\ntubes\nLabel the tubes").materials == nil)
        #expect(ProtocolDraft("1. Mix\nMaterials:\n2. Tap\n\nLook").materials == nil)
        #expect(ProtocolDraft("Solutions go in the rack\n\nMix").steps.count == 2)
        #expect(ProtocolDraft("Buffer preparation:\nMix\n\nTap").materials == nil)
    }

    @Test func aMovedNumberIsNoticed() {
        #expect(ProtocolDraft("1. Mix\na. Tap\nb. Look\n2. Repeat step 1").hasMovedReferences)
        #expect(!ProtocolDraft("1. Mix\n2. Repeat step 1").hasMovedReferences)
        #expect(!ProtocolDraft("1. Mix\na. Tap\nb. Look").hasMovedReferences)
    }

    // MARK: Nothing goes missing

    private static let hard = [
        withMaterials,
        "# Example\n## Materials\n* tubes\n1.5 mL rack\n## Steps\nStep 1: Mix\nStep 2: StepWait for\n5 min\n## Notes\nKeep it\n## End",
        "1. One:\n a. Two\n b. Three\n    more\n\n\tdeep\n2.\nFour\n3) Five\n- Six\n   - Seven\n(a) Eight\n1.1 Nine\n37. Ten",
        "Tube\tTime\n1\tone\n2\ttwo\nloose\ttab\n|a|b|\n|-|-|\n|c||\n\nMaterials\n\nlast:",
        "Reagents\n\nReagents\nx\n\nReagents:\ny",
        "a. b. c.\nb. x\ni. y\nii. z\nE. coli\n5.\n6.\n#\n# \n#x\n:\nPART B\n\n\n",
        "A\n\nMaterials:\nq\tr\ns\tt\nDay 1\n1\tu\n2\tv\n\nw\tz\n1\ty",
    ]

    /// Every word of the text has to be somewhere in the draft.
    @Test(arguments: hard) func noLineGoesMissing(text: String) {
        var draft = ProtocolDraft(text)
        func words(_ text: String) -> [String] {
            text.split { !$0.isLetter && !$0.isNumber }.map(String.init).filter { $0.contains(where: \.isLetter) }.sorted()
        }
        // Letters in front of a line are the only words that come off.
        let markers = text.components(separatedBy: .newlines).reduce(into: "") { result, line in
            _ = line.trimmed.firstMatch(of: /^(?:\(?([a-z]{1,2})[.)]|([Ss]tep)\s+\d+[.):])\s/).map { result += " \($0.1 ?? $0.2 ?? "")" }
        }
        func all(_ draft: ProtocolDraft) -> String {
            let content = draft.content(named: draft.name ?? "")
            return ([content.name, content.notes] + content.steps.flatMap { [$0.name, $0.notes] }).joined(separator: "\n")
        }
        func missing(_ draft: ProtocolDraft) -> [String] {
            var left = words(text)
            for word in words(all(draft)) { if let index = left.firstIndex(of: word) { left.remove(at: index) } }
            for word in words(markers) { if let index = left.firstIndex(of: word) { left.remove(at: index) } }
            return left
        }
        #expect(missing(draft).isEmpty)
        draft.makeMaterialsSteps()
        #expect(missing(draft).isEmpty)
        draft.makeMaterialsNotes()
        #expect(missing(draft).isEmpty)
    }

    @Test func capitalsAreNoHeadingsIfEverythingIsInCapitals() {
        let text = "THAW THE TUBES ON ICE\nADD SAMPLE ONE\nMIX IT GENTLY\nPUT IT ON THE PLATE"
        #expect(ProtocolSplitter.split(text).steps.count == 4)
        #expect(ProtocolSplitter.split("FIRST PART\nMix the tubes\nShake the tubes\nSECOND PART\nMix again").steps.count == 3)
    }
}
