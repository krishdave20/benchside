import Testing

@testable import Benchside

struct SpokenSpotTests {
    @Test(arguments: [
        ("box A C4", "C4", "box A"), ("Box A, C4", "C4", "Box A"), ("C4 of box A", "C4", "box A"),
        ("C4 in box A in freezer 2", "C4", "box A in freezer 2"), ("box A in freezer 2 at D12", "D12", "box A in freezer 2"),
        ("box a c four", "C4", "box a"), ("box a see for", "C4", "box a"), ("spot C4", "C4", nil), ("a 1", "A1", nil),
        ("box a position b twelve", "B12", "box a"), ("C4 of box B2", "C4", "box B2"), ("box B2 C4", "C4", "box B2"),
        ("P24", "P24", nil),
    ] as [(String, String, String?)])
    func findsTheSpot(said: String, spot: String, place: String?) throws {
        let words = try #require(SpotWords(said))
        guard case .well(let well) = words.spot else {
            Issue.record("\(words)")
            return
        }
        #expect(well.name == spot && words.place == place)
    }

    @Test(arguments: [
        ("next free in box A", "box A"), ("the next free spot in box A", "box A"), ("box A next empty one", "box A"),
        ("first free of the rack", "rack"), ("next free", nil),
    ] as [(String, String?)])
    func findsTheNextFree(said: String, place: String?) {
        #expect(SpotWords(said)?.spot == .nextFree && SpotWords(said)?.place == place)
    }

    /// "Box B 4" could be a box or a row, so nobody guesses.
    @Test(arguments: ["box A", "freezer 2", "a 4 degree fridge", "the door", "box b 4", "C25", "Q1", "C0", "", "minus 80"])
    func nothingElseIsASpot(said: String) {
        #expect(SpotWords(said) == nil)
    }

    @Test(arguments: [
        ("box A C4", "D2", "box A D2"), ("box A", "D2", "box A D2"), ("C4", "box A", "box A C4"),
        ("box A C4", "box B", "box B"), ("box A C4", "box B D2", "box B D2"), ("next free", "box A", "box A next free"),
        (nil, "C4", "C4"),
    ] as [(String?, String, String)])
    func aReplyChangesOnlyWhatItNames(old: String?, reply: String, new: String) {
        #expect(SpotWords.joining(old, reply) == new)
    }
}
