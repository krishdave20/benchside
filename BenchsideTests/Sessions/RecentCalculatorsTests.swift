import Testing

@testable import Benchside

@Suite struct RecentCalculatorsTests {
    @Test func theLastFourComeFirstWithoutRepeats() {
        var saved = ""
        for used: Calculator in [.gel, .dilution, .molarity, .gel, .force, .split] {
            saved = RecentCalculators.adding(used, to: saved)
        }
        #expect(RecentCalculators.read(saved) == [.split, .force, .gel, .molarity])
        #expect(RecentCalculators.read("gone,gel") == [.gel])
    }
}
