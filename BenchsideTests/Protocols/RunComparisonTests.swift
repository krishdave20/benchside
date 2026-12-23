import Foundation
import Testing

@testable import Benchside

@Suite struct RunComparisonTests {
    private typealias F = ProtocolFixtures
    private typealias W = WeekFixtures
    private let saved: BenchProtocol

    init() throws { saved = try F.saved() }

    private func run(at seconds: Double) throws -> ProtocolRun { try ProtocolRun(of: saved, at: F.at(seconds)) }

    private func mix(_ volume: Double, bottle: LoggedCalculation.Bottle? = nil) -> LogEntry.Content {
        .calculation(LoggedCalculation(
            CalculationRecord(
                kind: .dilution, inputs: [RecordedItem(.finalVolume, Volume(volume, .milliliters))], formula: "",
                results: [], warnings: []),
            reagent: "Reagent", bottle: bottle))
    }

    private func session(_ run: ProtocolRun, _ contents: [LogEntry.Content], day: Double) throws -> Session {
        try W.session([W.step("Step A", run: run.id)] + contents, start: F.at(day * 86400))
    }

    @Test func twoRunsThatWentTheSameHaveNothingToShow() throws {
        let (one, other) = (try run(at: 0), try run(at: 100))
        let comparison = try #require(RunComparison(one, other, sessions: []))
        #expect(!comparison.hasDifferences)
        #expect(comparison.sharedBottles.isEmpty)
    }

    @Test func onlyRunsOfOneProtocolCompare() throws {
        let one = try run(at: 0)
        #expect(RunComparison(one, one, sessions: []) == nil)
        #expect(RunComparison(one, try F.run(), sessions: []) == nil)
    }

    @Test func aSkippedStepIsADifferenceAndADoneOneIsNot() throws {
        var (one, other) = (try run(at: 0), try run(at: 100))
        try one.next(at: F.at(1))
        try one.skip(reason: "no ice", at: F.at(2))
        try other.next(at: F.at(500))
        try other.next(at: F.at(900))
        // Given the other way round, the earlier run still comes first.
        let comparison = try #require(RunComparison(other, one, sessions: []))
        #expect(comparison.outcomes.map(\.name) == ["Step B"])
        #expect(comparison.outcomes.first?.earlier.outcome == .skipped(reason: "no ice"))
        #expect(comparison.outcomes.first?.later.outcome == .done)
    }

    @Test func onlyNumbersThatDifferAreListed() throws {
        let (one, other) = (try run(at: 0), try run(at: 86400))
        let warm = LogEntry.Content.reading(LoggedValue("Anneal", .temperature(Temperature(58, .celsius))))
        let hot = LogEntry.Content.reading(LoggedValue("anneal", .temperature(Temperature(60, .celsius))))
        let comparison = try #require(RunComparison(one, other, sessions: [
            session(one, [mix(5), warm], day: 0), session(other, [mix(5), hot], day: 1),
        ]))
        #expect(comparison.values.map(\.subject) == [.reading("anneal")])
        let rows = comparison.values.flatMap(CompareText().rows)
        #expect(rows.map(\.then) == ["58\u{00A0}°C"])
        #expect(rows.map(\.now) == ["60\u{00A0}°C"])
    }

    @Test func sharedBottlesAreMatchedByIdAndNotByName() throws {
        let (one, other) = (try run(at: 0), try run(at: 86400))
        let amp = LoggedCalculation.Bottle(id: UUID(), name: "Amp")
        let twin = LoggedCalculation.Bottle(id: UUID(), name: "Tris")
        let comparison = try #require(RunComparison(one, other, sessions: [
            session(one, [mix(5, bottle: amp), mix(5, bottle: twin)], day: 0),
            session(other, [mix(5, bottle: .init(id: amp.id, name: "Amp, new label")), mix(5, bottle: .init(id: UUID(), name: "Tris"))], day: 1),
        ]))
        #expect(comparison.sharedBottles == [amp])
    }

    @Test func oneSessionWithBothRunsListsNoNumbers() throws {
        let (one, other) = (try run(at: 0), try run(at: 100))
        let both = try W.session([W.step("Step A", run: one.id), mix(5), W.step("Step A", run: other.id), mix(9)])
        let comparison = try #require(RunComparison(one, other, sessions: [both]))
        #expect(comparison.sharesSession)
        #expect(comparison.values.isEmpty)
    }
}
