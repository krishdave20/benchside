import Foundation
import Testing

@testable import Benchside

@Suite struct WrappedLinesTests {
    private static let long = "Label every one of the tubes and put them back in the rack by the"

    @Test(arguments: [
        ("Wait for\n5 min", "Wait for 5 min"), ("Wait 5-\n10 min", "Wait 5-10 min"), ("Wait 3 x\n5 min", "Wait 3 x 5 min"),
        ("Leave at\n37. Mix", "Leave at 37. Mix"), ("1.\nMix\n2.\nWait 5 min", "1. Mix\n2. Wait 5 min"),
        ("Mix it all to\u{AD}\ngether", "Mix it all together"), ("Use the ice-\ncold rack", "Use the ice-cold rack"),
        (long + "\nwindow. Mix.", long + " window. Mix."),
    ])
    func brokenSentencesAreJoined(text: String, joined: String) {
        #expect(WrappedLines.joinPage(text) == joined)
    }

    @Test(arguments: [
        "Mix\nWait 5 min", "1. Mix with\n2. Wait", "1. Mix with the\n- Tap", "tubes\nrack\npen", "Mix\n\nfor the\n\nWait",
        "Tube\tTime for\nA\t5 min", "Take vitamin A\nMix", "# Part one of\n## Part two",
        long + " window.\nMix well", "Mix.\n" + long + " window\n\nMix",
    ])
    func otherLinesStayApart(text: String) {
        #expect(WrappedLines.joinPage(text) == text)
    }

    /// Whatever is joined, no letter or number is lost or moved.
    @Test func nothingIsLost() {
        let text = "\(Self.long)\nwindow\nand 5-\n10 more\n3.\n4. Mix\n  a. for the\n\n\t\nEnd of"
        func letters(_ text: String) -> String { text.filter { !$0.isWhitespace } }
        #expect(letters(WrappedLines.joinPage(text)) == letters(text))
    }
}
