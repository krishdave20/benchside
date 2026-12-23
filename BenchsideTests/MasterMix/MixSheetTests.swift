import Foundation
import Testing

@testable import Benchside

@MainActor @Suite struct MixSheetTests {
    private let us = Locale(identifier: "en_US")

    /// 12.5 + 1.25 + 9 µL shared, and 1 µL into each tube.
    private func sheet(reactions: String = "10", extra: String = "10", kind: MixSheet.Extra = .percent) -> MixSheet {
        var sheet = MixSheet()
        sheet.reagents = [
            .init(name: "2X mix", volume: "12.5"), .init(name: "primer", volume: "1.25"),
            .init(name: "template", volume: "1", isAddedPerTube: true), .init(name: "water ", volume: "9"), .init(),
        ]
        (sheet.reactions, sheet.extra, sheet.extraKind) = (reactions, extra, kind)
        return sheet
    }

    private func plan(_ sheet: MixSheet) throws -> MixSheet.Plan {
        guard case .done(let plan) = sheet.outcome(locale: us) else {
            Issue.record("\(sheet.outcome(locale: us))")
            throw CancellationError()
        }
        return plan
    }

    // MARK: Amounts

    /// 10 reactions and 10 percent are 11 portions.
    @Test func theListHasTheTotals() throws {
        let sheet = sheet()
        let plan = try plan(sheet)
        #expect(plan.rows.map(\.name) == ["2X mix", "primer", "water"])
        #expect(plan.rows.map(\.id) == [sheet.reagents[0].id, sheet.reagents[1].id, sheet.reagents[3].id])
        for (row, expected) in zip(plan.rows, [137.5, 13.75, 99]) { #expect(close(row.volume, Volume(expected, .microliters))) }
        #expect(plan.record.inputs.contains { $0.field == .addedPerTube && $0.name == "template" })
    }

    /// 22.75 µL a reaction: 12 portions with two extra, and 10 × 22.75 + 22.75 with 22.75 µL extra.
    @Test func theExtraCanBeReactionsOrAVolume() throws {
        let two = try plan(sheet(extra: "2", kind: .reactions))
        #expect(close(two.rows[0].volume, Volume(150, .microliters)))
        let dead = try plan(sheet(extra: "22.75", kind: .microliters))
        #expect(close(dead.rows[0].volume, Volume(137.5, .microliters)))
        let none = try plan(sheet(extra: "0"))
        #expect(close(none.rows[0].volume, Volume(125, .microliters)))
    }

    @Test func aNewOneIsEmptyAndTheExtraIsNeverAssumed() {
        #expect(MixSheet().isBlank && MixSheet().outcome(locale: us) == .incomplete)
        #expect(sheet(extra: "").outcome(locale: us) == .incomplete)
        #expect(sheet(reactions: " ").outcome(locale: us) == .incomplete)
    }

    @Test func aHalfWrittenReagentStopsTheList() {
        var one = sheet()
        one.reagents[1].volume = ""
        #expect(one.outcome(locale: us) == .incomplete)
        one.reagents[1].volume = "1,25"
        #expect(one.outcome(locale: us) == .unreadable("primer"))
        #expect(sheet(reactions: "2.5").outcome(locale: us) == .unreadable(CalculationText().name(.reactions)))
        #expect(sheet(reactions: "0").outcome(locale: us) == .refused(.notPositive(.reactions)))
    }

    // MARK: Ticks

    @Test func tickingEveryReagentFinishesTheTube() throws {
        var sheet = sheet()
        let plan = try plan(sheet)
        #expect(!sheet.isAllIn(plan))
        for row in plan.rows { sheet.toggle(row) }
        #expect(sheet.isAllIn(plan))
        sheet.toggle(plan.rows[1])
        #expect(sheet.state(of: plan.rows[1]) == .waiting && !sheet.isAllIn(plan))
    }

    /// The danger is a tick from 10 reactions standing next to the volume for 20.
    @Test func aTickDoesNotSurviveAChangedAmount() throws {
        var sheet = sheet(extra: "0")
        let before = try plan(sheet)
        sheet.toggle(before.rows[0])
        sheet.reactions = "20"
        let after = try plan(sheet)
        #expect(sheet.state(of: after.rows[0]) == .changed(from: before.rows[0].volume))
        #expect(!sheet.isAllIn(after))
        // Back to the old amount, it is right again.
        #expect(sheet.state(of: before.rows[0]) == .isIn)
        sheet.toggle(after.rows[0])
        #expect(sheet.state(of: after.rows[0]) == .isIn)
    }

    @Test func aReagentTakenOffTheListIsStillInTheTube() throws {
        var sheet = sheet()
        let row = try plan(sheet).rows[1]
        sheet.toggle(row)
        sheet.reagents.removeAll { $0.id == row.id }
        #expect(sheet.strays(try plan(sheet)) == [.init(name: "primer", volume: row.volume)])
    }

    @Test func aNewTubeKeepsTheAmounts() throws {
        var sheet = sheet()
        for row in try plan(sheet).rows { sheet.toggle(row) }
        let reagents = sheet.reagents
        sheet.startAgain()
        #expect(sheet.added.isEmpty && sheet.reagents == reagents)
    }

    // MARK: Next and back

    @Test func nextGoesDownTheListAndBackComesUpAgain() throws {
        var sheet = sheet()
        let plan = try plan(sheet)
        #expect(sheet.next(in: plan) == plan.rows[0])
        // Passed over, so it comes up again.
        sheet.toggle(plan.rows[1])
        #expect(sheet.next(in: plan) == plan.rows[0])
        sheet.toggle(plan.rows[0])
        #expect(sheet.next(in: plan) == plan.rows[2])
        let last = sheet.back()
        #expect(last == plan.rows[0].name && sheet.next(in: plan) == plan.rows[0])
        let (first, nothing) = (sheet.back(), sheet.back())
        #expect(first == plan.rows[1].name && nothing == nil && sheet.added.isEmpty)
    }

    /// The button only ever offers what is not in yet. A changed amount needs a look at the tube.
    @Test func aChangedAmountIsNotNext() throws {
        var sheet = sheet(extra: "0")
        let before = try plan(sheet)
        for row in before.rows.prefix(2) { sheet.toggle(row) }
        sheet.reactions = "20"
        let after = try plan(sheet)
        #expect(sheet.next(in: after) == after.rows[2])
        sheet.toggle(after.rows[0])
        let name = sheet.back()
        #expect(name == after.rows[0].name)
        #expect(sheet.state(of: after.rows[0]) == .changed(from: before.rows[0].volume))
    }

    @Test func anOldMixStillOpens() throws {
        let sheet = sheet()
        let old = try JSONEncoder().encode(sheet)
        let words = String(decoding: old, as: UTF8.self)
        #expect(!words.contains("taps") && !words.contains("touched") && !words.contains("used") && !words.contains("\"plate\""))
        #expect(try JSONDecoder().decode(MixSheet.self, from: old) == sheet)
    }

    // MARK: Saving

    /// Goes through a real database, and drops everything that was in memory.
    @Test func ticksAreThereAfterTheAppIsKilled() throws {
        let file = try ItemFile.mixes.container(inMemory: true)
        var sheet = sheet()
        sheet.isMixing = true
        let plan = try plan(sheet)
        sheet.toggle(plan.rows[0])
        ItemKeeper(store: ItemStore<MixSheet>(container: file)).put(sheet)
        let opened = try #require(ItemKeeper(store: ItemStore<MixSheet>(container: file)).items.first)
        #expect(opened == sheet)
        #expect(opened.isMixing)
        #expect(opened.state(of: plan.rows[0]) == .isIn && opened.state(of: plan.rows[1]) == .waiting)
    }

    @Test func aMixIsWrittenDownOnceForEachTube() throws {
        let log = SessionLog(sessions: FakeItemStore<Session>(), notes: FakeItemStore<LogEntry>(), now: { TimerFixtures.start })
        log.start()
        var sheet = sheet()
        let answer = LoggedCalculation(try plan(sheet).record)
        sheet.kept.finish(answer, in: log)
        // The app was closed and opened again.
        var opened = try JSONDecoder().decode(MixSheet.self, from: JSONEncoder().encode(sheet))
        opened.kept.finish(answer, in: log)
        #expect(log.current?.entries.count == 1)
        opened.startAgain()
        opened.kept.finish(answer, in: log)
        #expect(log.current?.entries.count == 2)
    }

    @Test func everyChoiceHasText() {
        for kind in MixSheet.Extra.allCases { #expect(Copy.lookup("mix.extra.\(kind.rawValue)") != nil) }
        for line in 1...3 { #expect(Copy.lookup("mix.done.\(line)") != nil && Copy.plain("mix.done.\(line)") != nil) }
    }
}
