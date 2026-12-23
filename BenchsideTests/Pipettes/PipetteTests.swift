import Foundation
import Testing

@testable import Benchside

/// The ranges here are only examples for the tests. The app has none of its own.
@MainActor @Suite struct PipetteTests {
    private let us = Locale(identifier: "en_US")
    private let text = PipetteText(quantities: QuantityText(locale: Locale(identifier: "en_US")))

    private func pipette(_ name: String?, _ low: Double, _ high: Double, _ color: Pipette.Color? = nil) -> Pipette {
        Pipette(name: name, smallest: Volume(low, .microliters), largest: Volume(high, .microliters), color: color)
    }

    private func item(_ microliters: Double, _ field: Field = .stockVolume) -> RecordedItem {
        RecordedItem(field, Volume(microliters, .microliters))
    }

    private var kit: BenchKit {
        BenchKit(pipettes: [pipette("B", 20, 200, .yellow), pipette("A", 2, 20, .yellow), pipette("C", 100, 1000)])
    }

    // MARK: Picking

    @Test(arguments: [(1.0, []), (2, ["A"]), (5, ["A"]), (20, ["A", "B"]), (150, ["B", "C"]), (1000, ["C"]), (1001, [])] as [(Double, [String])])
    func everyPipetteThatFitsIsNamed(volume: Double, names: [String]) {
        #expect(kit.pipettes(for: item(volume)).compactMap(\.name) == names)
    }

    @Test func theEndsOfARangeSurviveRounding() {
        #expect(kit.pipettes(for: item(0.1 * 3 * 1000 / 15)).compactMap(\.name) == ["A", "B"])
        #expect(kit.pipettes(for: item(20.004)).compactMap(\.name) == ["A", "B"])
        #expect(kit.pipettes(for: item(20.1)).compactMap(\.name) == ["B"])
    }

    @Test func nothingShowsWithoutPipettesOrForOtherThings() {
        #expect(BenchKit().pipettes(for: item(10)).isEmpty)
        #expect(kit.pipettes(for: item(0)).isEmpty)
        #expect(kit.pipettes(for: item(10, .totalMix)).isEmpty)
        #expect(kit.pipettes(for: item(10, .volumeLeftPerWell)).isEmpty)
        #expect(kit.pipettes(for: RecordedItem(.mass, Mass(10, .micrograms))).isEmpty)
    }

    @Test func twoOfTheSameAreOneAnswer() {
        let twins = BenchKit(pipettes: [pipette("A", 2, 20), pipette("a", 2, 20)])
        #expect(twins.pipettes(for: item(5)).count == 1)
    }

    // MARK: Words

    @Test func theColorAndTheNameOrRangeAreAlwaysWritten() {
        #expect(text.label(pipette("P20", 2, 20, .yellow)) == "P20, yellow")
        #expect(text.label(pipette("P20", 2, 20)) == "P20")
        #expect(text.label(pipette(nil, 2, 20, .blue)).replacingOccurrences(of: "\u{00A0}", with: " ") == "2 to 20 µL, blue")
        #expect(text.label(pipette(nil, 2, 20, .blue), spoken: true) == "2 to 20 microliters, blue")
        #expect(text.range(pipette(nil, 100, 1000), spoken: true) == "100 to 1,000 microliters")
        #expect(text.range(pipette(nil, 500, 5000), spoken: true) == "0.5 to 5 milliliters")
    }

    @Test func twoWithTheSameNameAlsoShowTheirRange() {
        let (one, other) = (pipette("mine", 2, 20, .red), pipette("Mine", 20, 200, .red))
        #expect(text.label(one, among: [one, other], spoken: true) == "mine, 2 to 20 microliters, red")
    }

    @Test func everyColorHasAName() {
        for color in Pipette.Color.allCases { #expect(Copy.lookup("pipette.color.\(color.rawValue)") != nil) }
        for problem in PipetteDraft.Problem.allCases { #expect(Copy.lookup("pipette.problem.\(problem.rawValue)") != nil) }
    }

    // MARK: Entering

    private func draft(_ low: String, _ high: String, name: String = "") -> PipetteDraft {
        var draft = PipetteDraft()
        (draft.smallest, draft.largest, draft.name) = (low, high, name)
        return draft
    }

    @Test func aNewOneStartsEmpty() {
        let draft = PipetteDraft()
        #expect(draft.smallest.isEmpty && draft.largest.isEmpty && draft.name.isEmpty && draft.color == nil)
    }

    @Test func aNameAndAColorAreOptional() throws {
        let saved = try draft("0.5", "10", name: "  ").pipette(among: [], locale: us)
        #expect(saved.name == nil && saved.color == nil)
        #expect(close(saved.smallest, Volume(0.5, .microliters)) && close(saved.largest, Volume(10, .microliters)))
    }

    @Test func aRangeThatMakesNoSenseIsRefused() {
        let bad: [(String, String, PipetteDraft.Problem)] = [
            ("", "20", .noRange), ("2", " ", .noRange), ("2,5", "20", .unreadable), ("0", "20", .notPositive),
            ("20", "2", .upsideDown), ("20", "20", .upsideDown),
        ]
        for (low, high, problem) in bad {
            #expect(throws: problem) { try draft(low, high).pipette(among: [], locale: us) }
        }
    }

    @Test func aTwinNeedsSomethingToTellItApart() throws {
        let first = try draft("2", "20").pipette(among: [], locale: us)
        #expect(throws: PipetteDraft.Problem.twin) { try draft("2", "20").pipette(among: [first], locale: us) }
        var second = draft("2", "20")
        second.color = .green
        #expect(try second.pipette(among: [first], locale: us).color == .green)
        // Saving the same one again is no twin.
        #expect(try PipetteDraft(first, locale: us).pipette(among: [first], locale: us) == first)
    }

    // MARK: Saving

    @Test func theyAreSavedWithTheColorByName() throws {
        let store = FakeItemStore<Pipette>()
        let rack = ItemKeeper(store: store)
        let mine = pipette("P20", 2, 20, .yellow)
        rack.put(mine)
        #expect(ItemKeeper(store: store).items == [mine])
        let offer = rack.delete(mine)
        #expect(store.saved.isEmpty)
        offer.undo()
        #expect(store.saved == [mine])
        let json = try #require(String(data: JSONEncoder().encode(mine), encoding: .utf8))
        #expect(json.contains(#""color":"yellow""#))
    }

    @Test func oneWithoutANameOrColorCanBeRead() throws {
        let json = #"{"id":"00000000-0000-0000-0000-000000000001","smallest":{"baseValue":2e-06},"largest":{"baseValue":2e-05}}"#
        let read = try JSONDecoder().decode(Pipette.self, from: Data(json.utf8))
        #expect(read.name == nil && read.color == nil)
    }
}
