import Foundation
import Testing

@testable import Benchside

@Suite struct PrepPlannerTests {
    private typealias P = PrepPlanner

    private func need(
        _ step: Range<Int>?, lead: Int = 600, thing: String? = "oven", degrees: Double? = nil, moved: Int? = nil
    ) -> P.Need {
        let step_ = ProtocolStep(name: "Bake", temperature: degrees.map { Temperature($0, .celsius) })
        let ahead = ReadyAhead(
            preparation: Preparation(kind: .heat, thing: thing), step: step_, index: 1, knownTime: TimeSpan(0, .seconds), untimed: [])
        return P.Need(job: UUID(), ahead: ahead, number: 2, step: step, lead: lead, moved: moved)
    }

    private func work(_ range: Range<Int>, _ name: String = "Knead") -> P.Busy { .init(range: range, what: .work(name)) }

    private func one(_ need: P.Need, _ busy: P.Busy...) throws -> P.Item {
        try #require(P.plan([need], around: busy).groups.first?.first)
    }

    @Test func itIsDueByTheLeadTimeTheyAskedFor() throws {
        let item = try one(need(3000..<3600))
        #expect(item.at == 2400)
        #expect(item.leaves == 600 && !item.isShort && !item.isEarly && item.clash == nil)
    }

    @Test func aMomentThatHasPassedBecomesNow() throws {
        let item = try one(need(300..<900))
        #expect(item.at == 0)
        #expect(item.leaves == 300 && item.isShort)
    }

    @Test func itGoesBeforeWorkAndNotIntoIt() throws {
        let item = try one(need(3000..<3600), work(2000..<2500))
        #expect(item.at == 2000)
        #expect(item.isEarly && item.clash == nil && !item.isShort)
    }

    @Test func workThatBeginsAtThatMomentIsNotInTheWay() throws {
        #expect(try one(need(3000..<3600), work(2400..<3000)).at == 2400)
        #expect(try one(need(3000..<3600), work(1800..<2400)).at == 2400)
    }

    @Test func stepsWithoutABreakAreOneStretch() throws {
        let item = try one(need(3000..<3600), work(2200..<2600), work(1900..<2200, "Weigh"), work(2600..<2800, "Shape"))
        #expect(item.at == 1900)
    }

    @Test func longWorkIsAClashWithChoices() throws {
        let item = try one(need(9000..<9600), work(3000..<8800))
        #expect(item.clash == .init(what: .work("Knead"), before: 3000, during: 8400, after: 8800))
        #expect(item.at == 3000 && item.isEarly)
    }

    @Test func handsBusySinceTheStartLeaveNoMomentBefore() throws {
        let item = try one(need(3000..<3600), work(0..<2700))
        #expect(item.clash == .init(what: .work("Knead"), before: nil, during: 2400, after: 2700))
        #expect(item.at == 2400)
        // The same if it should have been done by now.
        let late = try one(need(300..<900), work(0..<300))
        #expect(late.clash?.after == 300)
    }

    @Test func lunchCanBeInTheWay() throws {
        let item = try one(need(9000..<9600), .init(range: 7000..<8800, what: .lunch))
        #expect(item.clash?.what == .lunch && item.clash?.after == 8800)
    }

    @Test func aMeetingUnderWayIsInTheWay() throws {
        let item = try one(need(3000..<3600), .init(range: -600..<2700, what: .meeting("Lab meeting")))
        #expect(item.clash == .init(what: .meeting("Lab meeting"), before: nil, during: 2400, after: 2700))
    }

    @Test func theirOwnTimeWins() throws {
        let item = try one(need(3000..<3600, moved: 2900), work(2800..<3000))
        #expect(item.at == 2900 && item.clash == nil)
        #expect(item.leaves == 100 && item.isShort)
        #expect(try one(need(3000..<3600, moved: -50)).at == 0)
    }

    @Test func thingsCloseTogetherAreDoneInOneGo() {
        let plan = P.plan([need(3500..<3600), need(3000..<3600), need(3601..<3700)], around: [])
        #expect(plan.groups.map(\.count) == [2, 1])
        // At the earlier time, so neither is late.
        #expect(plan.groups[0].map(\.at) == [2400, 2400])
        #expect(plan.groups[0].allSatisfy { !$0.isShort })
    }

    @Test func aTimeTheyPickedStaysOnItsOwn() {
        #expect(P.plan([need(3000..<3600), need(3000..<3600, moved: 2450)], around: []).groups.count == 2)
    }

    @Test func aStepNobodyCanTimeGetsNoTime() {
        let plan = P.plan([need(nil)], around: [])
        #expect(plan.groups.isEmpty && plan.untimed.count == 1 && !plan.isEmpty)
    }

    @Test func oneOvenCannotHaveTwoTemperatures() {
        let (hot, warm) = (need(3000..<4000, degrees: 200), need(3500..<4500, thing: "Oven", degrees: 80))
        #expect(P.plan([hot, warm], around: []).rivals == [.init(first: hot, second: warm)])
        #expect(P.plan([hot, need(3500..<4500, degrees: 200)], around: []).rivals.isEmpty)
        #expect(P.plan([hot, need(3500..<4500, thing: "kettle", degrees: 80)], around: []).rivals.isEmpty)
        #expect(P.plan([hot, need(9000..<9500, degrees: 80)], around: []).rivals.isEmpty)
    }
}
