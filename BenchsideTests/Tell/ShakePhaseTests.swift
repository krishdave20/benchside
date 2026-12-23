import Testing

@testable import Benchside

struct ShakePhaseTests {
    @Test func aQuestionComesFirst() {
        #expect(Conversation.Phase.askingNote.needsAnswer)
        #expect(Conversation.Phase.askingTime(name: nil, wasUnclear: false).needsAnswer)
        #expect(!Conversation.Phase.idle.needsAnswer)
    }
}
