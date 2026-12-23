import Testing

@testable import Benchside

@MainActor @Suite struct VarietyTests {
    @Test func neverTheSameTwiceInARow() {
        let variety = Variety(random: { _ in 0 })
        let ways = ["a", "b", "c"]
        #expect(variety.pick(ways) == "a" && variety.pick(ways) == "b" && variety.pick(ways) == "a")
        #expect(variety.pick(["only"]) == "only" && variety.pick([]) == nil)
    }

    /// However it is said, the facts have to be in it.
    @Test(arguments: ["said.timer.named", "said.left", "said.left.paused"])
    func everyWayHasTheFacts(key: String) {
        let ways = Copy.ways(key, "NAME", "TIME")
        #expect(ways.count > 1)
        for way in ways { #expect(way.contains("NAME") && way.contains("TIME"), "\(way)") }
    }

    @Test func aTimerAndANoteKeepTheirWords() {
        for way in Copy.ways("said.timer", "TIME") { #expect(way.contains("TIME")) }
        for way in Copy.ways("said.note", "WORDS") + Copy.ways("notice.notUnderstood", "WORDS") { #expect(way.contains("WORDS")) }
    }
}
