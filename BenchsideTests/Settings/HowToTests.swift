import Lexicon
import Testing

@testable import Benchside

@MainActor @Suite struct HowToTests {
    @Test(arguments: HowTo.allCases) func everyPartIsExplained(part: HowTo) {
        for ending in ["", ".body", ".open"] { #expect(Copy.lookup("howto.\(part.rawValue)\(ending)") != nil, "\(ending)") }
        #expect((2...4).contains(part.steps.count) && (2...4).contains(part.phrases.count))
    }

    @Test func theStartIsShort() { #expect(HowTo.start.count == 3) }

    /// The page must not teach anything that is not understood.
    @Test(arguments: HowTo.allCases) func everyPhraseWorks(part: HowTo) throws {
        let parser = IntentParser(lexicon: try LabLexicon.bundled())
        for phrase in part.phrases {
            if parser.parse(phrase).confidence == .high { continue }
            // A sum is no request for the parser. It is worked out by the conversation.
            var conversation = Conversation(parser: parser)
            _ = conversation.hear(phrase)
            switch conversation.phase {
            case .answered, .done: break
            default: Issue.record("\(phrase): \(conversation.phase)")
            }
        }
    }
}
