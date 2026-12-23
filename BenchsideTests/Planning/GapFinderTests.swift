import Foundation
import Testing

@testable import Benchside

@Suite struct GapFinderTests {
    private let tea = UUID()
    private let toast = UUID()

    private func placed(_ name: String, _ start: Int, _ seconds: Int, hands: Bool = false) -> DayPlanner.Placed {
        .init(job: tea, block: .init(step: UUID(), name: name, seconds: seconds, isHandsOn: hands), start: start)
    }

    private func gap(_ seconds: Int) -> GapFinder.Gap { .init(job: tea, step: "Steep", start: 0, end: seconds) }

    private func toast(_ steps: (String, Int?, Bool)...) -> [GapFinder.Candidate] {
        [.init(id: toast, steps: steps.map { .init(name: $0.0, seconds: $0.1, isHandsOn: $0.2) })]
    }

    // MARK: The gap

    @Test func theFirstWaitIsTheGap() {
        let gap = GapFinder.next([placed("Cool", 900, 300), placed("Pour", 600, 60, hands: true), placed("Steep", 0, 600)], around: [])
        #expect(gap == .init(job: tea, step: "Steep", start: 0, end: 600))
    }

    @Test func aGapEndsWhereHandsAreNeeded() {
        #expect(GapFinder.next([placed("Steep", 0, 600)], around: [400..<500, 700..<800])?.end == 400)
    }

    @Test func aWaitThatBeginsInLunchIsPassedOver() {
        let gap = GapFinder.next([placed("Steep", 100, 600), placed("Cool", 900, 300)], around: [0..<800])
        #expect(gap?.step == "Cool")
    }

    @Test func aFewSecondsAreNoGap() { #expect(GapFinder.next([placed("Drip", 0, 59)], around: []) == nil) }

    // MARK: What fits

    @Test func workFitsUpToItsOwnWait() {
        let filling = GapFinder.fill(gap(300), with: toast(("Slice", 120, true), ("Butter", 180, true), ("Brown", 900, false)))
        #expect(filling.fits == [.init(id: toast, steps: ["Slice", "Butter"], seconds: 300)])
    }

    @Test func aStretchIsNeverCutShort() {
        let filling = GapFinder.fill(gap(299), with: toast(("Slice", 120, true), ("Butter", 180, true)))
        #expect(filling == .init())
    }

    @Test func aStepWithoutATimeIsNamedAndLeftOut() {
        let filling = GapFinder.fill(gap(300), with: toast(("Slice", 120, true), ("Butter", nil, true)))
        #expect(filling.fits.isEmpty)
        #expect(filling.untimed == [.init(id: toast, step: "Butter")])
    }

    @Test func aMissingTimeAfterTheWaitDoesNotMatter() {
        let filling = GapFinder.fill(gap(300), with: toast(("Slice", 120, true), ("Brown", 900, false), ("Serve", nil, true)))
        #expect(filling.fits.map(\.steps) == [["Slice"]])
        #expect(filling.untimed.isEmpty)
    }

    @Test func oneThatOpensWithAWaitOnlyHasToBeStarted() {
        let filling = GapFinder.fill(gap(60), with: toast(("Brown", 900, false)))
        #expect(filling.fits == [.init(id: toast, steps: ["Brown"], seconds: 0)])
    }
}

@Suite struct SharedWorkTests {
    private let tea = UUID()
    private let toast = UUID()

    private func find(_ first: [Material], _ second: [Material], steps: ([String], [String]) = ([], [])) -> [SharedWork] {
        SharedWork.find(in: [
            .init(id: tea, materials: first, steps: steps.0), .init(id: toast, materials: second, steps: steps.1),
        ])
    }

    @Test func oneNameInTwoProtocolsIsShared() {
        let milk = Material(name: "Oat  milk", amount: .volume(Volume(10, .milliliters)))
        let more = Material(name: "oat milk ", amount: .volume(Volume(30, .milliliters)))
        let shared = find([milk, Material(name: "Tea")], [more])
        #expect(shared.count == 1)
        // Both amounts stay as they were written.
        #expect(shared.first?.uses.map(\.material) == [milk, more])
    }

    @Test func twiceInOneProtocolIsNotShared() {
        #expect(find([Material(name: "Milk"), Material(name: "Milk")], []).isEmpty)
        #expect(find([], [], steps: (["Stir", "Stir"], [])).isEmpty)
    }

    @Test func stepsAreMatchedToo() {
        let shared = find([], [], steps: (["Boil water", "Stir", "Stir"], ["boil water", "Slice"]))
        #expect(shared.map(\.name) == ["Boil water"])
        #expect(shared.first?.kind == .step)
    }
}
