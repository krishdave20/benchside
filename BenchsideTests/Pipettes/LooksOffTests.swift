import Foundation
import Testing

@testable import Benchside

/// The sizes here are only examples for the tests. The app has none of its own.
@MainActor @Suite struct LooksOffTests {
    private let us = Locale(identifier: "en_US")
    private let pipettes = [
        Pipette(smallest: Volume(2, .microliters), largest: Volume(20, .microliters)),
        Pipette(smallest: Volume(20, .microliters), largest: Volume(200, .microliters)),
    ]
    private let tubes = [Tube(size: Volume(2, .milliliters)), Tube(size: Volume(1.5, .milliliters))]

    /// Stock to add is `final` / `fold`.
    private func dilution(_ fold: Double, final: Double) throws -> CalculationRecord {
        try Dilution.stockVolume(
            stock: FoldConcentration(fold, .fold), target: FoldConcentration(1, .fold), finalVolume: Volume(final, .microliters)).record
    }

    // MARK: Too small

    /// 100 µL / 100 = 1 µL, and the smallest pipette starts at 2.
    @Test func aVolumeBelowEveryPipetteIsNamed() throws {
        let found = BenchKit(pipettes: pipettes).looksOff(try dilution(100, final: 100))
        guard case .belowEveryPipette(let items)? = found.first else { Issue.record("nothing said"); return }
        #expect(found.count == 1 && items.map(\.field) == [.stockVolume])
    }

    @Test func atTheEdgeOrAboveNothingIsSaid() throws {
        #expect(BenchKit(pipettes: pipettes).looksOff(try dilution(50, final: 100)).isEmpty)
        #expect(BenchKit(pipettes: pipettes).looksOff(try dilution(10, final: 100)).isEmpty)
        // Too much for every pipette is no reason to say anything.
        #expect(BenchKit(pipettes: pipettes).looksOff(try dilution(2, final: 1e6)).isEmpty)
    }

    @Test func nothingToAddIsNotTooSmall() throws {
        // Stock and target are the same, so there is no diluent.
        #expect(BenchKit(pipettes: pipettes).looksOff(try dilution(1, final: 100)).isEmpty)
    }

    @Test func whatGoesIntoEachTubeCountsToo() throws {
        let parts = [
            MixComponent(name: "a", volumePerReaction: Volume(10, .microliters)),
            MixComponent(name: "b", volumePerReaction: Volume(0.5, .microliters), isAddedPerTube: true),
        ]
        let record = try MasterMix.plan(components: parts, reactions: 4, overage: .percent(0)).record
        let found = BenchKit(pipettes: pipettes).looksOff(record)
        guard case .belowEveryPipette(let items)? = found.first else { Issue.record("nothing said"); return }
        #expect(items.map(\.name) == ["b"])
    }

    // MARK: Too full

    @Test func moreThanTheLargestTubeHoldsIsSaid() throws {
        let kit = BenchKit(tubes: tubes)
        guard case .overfills(let total, let largest)? = kit.looksOff(try dilution(10, final: 3000)).first else {
            Issue.record("nothing said")
            return
        }
        #expect(close(total, Volume(3, .milliliters)) && close(largest, Volume(2, .milliliters)))
        #expect(kit.looksOff(try dilution(10, final: 1800)).isEmpty)
        // Exactly full.
        #expect(kit.looksOff(try dilution(3, final: 2000)).isEmpty)
    }

    /// 10 reactions of 200 µL and 10 percent extra is 2.2 mL.
    @Test func aMasterMixAddsUpItsParts() throws {
        let parts = [150.0, 50].map { MixComponent(name: "\($0)", volumePerReaction: Volume($0, .microliters)) }
        let record = try MasterMix.plan(components: parts, reactions: 10, overage: .percent(10)).record
        #expect(close(try #require(record.poured), Volume(2.2, .milliliters)))
        #expect(BenchKit(tubes: tubes).looksOff(record).count == 1)
    }

    @Test func wellsAreNotATube() throws {
        let record = try SerialDilution.plan(
            start: FoldConcentration(10, .fold), factor: DilutionFactor(2, .fold), wells: 3, volumePerWell: Volume(3, .milliliters)).record
        #expect(record.poured == nil)
    }

    // MARK: Quiet

    @Test func anEmptyKitSaysNothing() throws {
        #expect(BenchKit().looksOff(try dilution(1e6, final: 1e6)).isEmpty)
    }

    /// 50 µL / 100 = 0.5 µL, which the record warns about by itself.
    @Test func theSameVolumeIsNotNamedTwice() throws {
        let record = try dilution(100, final: 50)
        #expect(record.warnings.count == 1)
        #expect(record.warnings(besides: BenchKit(pipettes: pipettes).looksOff(record)).isEmpty)
        #expect(record.warnings(besides: BenchKit().looksOff(record)) == record.warnings)
    }

    @Test func theLineSaysTheNumbers() throws {
        let text = LooksOffText(calculations: CalculationText(quantities: QuantityText(locale: us)))
        let found = BenchKit(pipettes: pipettes, tubes: [Tube(size: Volume(50, .microliters))]).looksOff(try dilution(100, final: 100))
        #expect(text.line(found, spoken: true)
            == "That looks off. Less than any of your pipettes takes: Stock to add, 1 microliter. It adds up to 100 microliters, and your largest tube holds 50 microliters.")
    }

    // MARK: Entering a size

    @Test func aSizeIsCheckedBeforeItIsSaved() throws {
        func draft(_ size: String, _ unit: Volume.Unit = .milliliters) -> TubeDraft {
            var draft = TubeDraft()
            (draft.size, draft.unit) = (size, unit)
            return draft
        }
        #expect(TubeDraft().size.isEmpty)
        let half = try draft("0.5").tube(among: [], locale: us)
        #expect(close(half.size, Volume(500, .microliters)))
        #expect(throws: TubeDraft.Problem.twin) { try draft("500", .microliters).tube(among: [half], locale: us) }
        #expect(try TubeDraft(half, locale: us).tube(among: [half], locale: us).id == half.id)
        for (size, problem) in [("", TubeDraft.Problem.noSize), ("1,5", .unreadable), ("0", .notPositive)] {
            #expect(throws: problem) { try draft(size).tube(among: [], locale: us) }
        }
        for problem in TubeDraft.Problem.allCases { #expect(Copy.lookup("tube.problem.\(problem.rawValue)") != nil) }
    }
}
