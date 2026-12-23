import Testing

@testable import Benchside

@Suite struct TranscriptPiecesTests {
    @Test func aNewGuessReplacesTheLastOne() {
        var pieces = TranscriptPieces()
        pieces.add("how much can", isSettled: false)
        pieces.add("how much kan for", isSettled: false)
        #expect(pieces.text == "how much kan for")
    }

    @Test func settledPiecesStay() {
        var pieces = TranscriptPieces()
        pieces.add("how much kan", isSettled: true)
        pieces.add("for ten", isSettled: false)
        #expect(pieces.text == "how much kan for ten")
        pieces.add(" for ten mils", isSettled: true)
        #expect(pieces.text == "how much kan for ten mils")
    }
}
