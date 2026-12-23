import Foundation
import Testing

@testable import Benchside

/// Only the plan itself, so these run without the app.
@Suite struct RotorPlanTests {
    /// The arrows added up in plain decimals, to check the whole-number test against something else.
    private func pull(_ filled: some Sequence<Int>, of places: Int) -> Double {
        var (x, y) = (0.0, 0.0)
        for place in filled {
            let angle = 2 * Double.pi * Double(place) / Double(places)
            x += cos(angle)
            y += sin(angle)
        }
        return (x * x + y * y).squareRoot()
    }

    /// Every way to fill a rotor, one by one. Larger sizes were checked the same way on a Mac, up to 48.
    @Test(arguments: 2...16) func aLayoutIsFoundExactlyWhenOneExists(places: Int) {
        let check = RootSum(places: places)
        var balanced = Set<Int>()
        for pattern in 1..<(1 << places) {
            let filled = (0..<places).filter { pattern >> $0 & 1 == 1 }
            let isBalanced = pull(filled, of: places) < 1e-9
            if isBalanced { balanced.insert(filled.count) }
            // The exact test costs more, so it is compared on every pattern of the smaller ones.
            if places <= 12, check.isZero(filled) != isBalanced { Issue.record("\(places): \(filled)") }
        }
        #expect(Set((1...places).filter { RotorPlan.layout(places: places, tubes: $0) != nil }) == balanced)
    }

    @Test(arguments: RotorPlan.sizes) func everyPlanPullsNowhere(places: Int) throws {
        let check = RootSum(places: places)
        for tubes in 1...places {
            let plan = try RotorPlan(places: places, tubes: tubes)
            let all = plan.tubePlaces + plan.balancePlaces
            #expect(plan.tubePlaces.count == tubes && Set(all).count == all.count, "\(places), \(tubes)")
            #expect(all.allSatisfy { (1...places).contains($0) })
            #expect(check.isZero(all.map { $0 - 1 }) && pull(all.map { $0 - 1 }, of: places) < 1e-9, "\(places), \(tubes)")
            // Never more balance tubes than needed.
            for fewer in tubes..<all.count { #expect(RotorPlan.layout(places: places, tubes: fewer) == nil) }
        }
    }

    @Test func theOnesPeopleKnow() throws {
        // Opposite each other, a triangle, and a triangle with a pair.
        #expect(try RotorPlan(places: 24, tubes: 2).tubePlaces == [1, 13])
        #expect(try RotorPlan(places: 24, tubes: 3).tubePlaces == [1, 9, 17])
        #expect(try RotorPlan(places: 12, tubes: 5).isBalancedAlone)
        // One tube needs one partner. In a rotor for 12, eleven need a twelfth.
        let one = try RotorPlan(places: 24, tubes: 1)
        #expect(one.tubePlaces == [1] && one.balancePlaces == [13])
        #expect(try RotorPlan(places: 12, tubes: 11).balancePlaces.count == 1)
        // Three in a rotor for 8 never balance, and four do.
        #expect(try RotorPlan(places: 8, tubes: 3).balancePlaces.count == 1)
        // In a rotor for 5 it is all or nothing.
        #expect(try RotorPlan(places: 5, tubes: 2).balancePlaces.count == 3)
        #expect(try RotorPlan(places: 6, tubes: 6).tubePlaces == [1, 2, 3, 4, 5, 6])
    }

    @Test func cyclotomicPolynomialsMatchATable() {
        #expect(RootSum.cyclotomic(1) == [-1, 1])
        #expect(RootSum.cyclotomic(5) == [1, 1, 1, 1, 1])
        #expect(RootSum.cyclotomic(6) == [1, -1, 1])
        #expect(RootSum.cyclotomic(12) == [1, 0, -1, 0, 1])
        #expect(RootSum.cyclotomic(30) == [1, 1, 0, -1, -1, -1, 0, 1, 1])
    }

    @Test func anUnbalancedOneFails() {
        #expect(!RootSum(places: 24).isZero([0, 11]))
        #expect(!RootSum(places: 6).isZero([0]))
        #expect(!RootSum(places: 6).isZero([0, 6]))
        #expect(RootSum(places: 6).isZero([1, 4]))
    }

    @Test func impossibleNumbersAreRefused() {
        #expect(throws: RotorPlan.Problem.noTubes) { try RotorPlan(places: 24, tubes: 0) }
        #expect(throws: RotorPlan.Problem.tooMany(places: 6)) { try RotorPlan(places: 6, tubes: 7) }
        for places in [-1, 0, 1, 49, .max] {
            #expect(throws: RotorPlan.Problem.places(2...48)) { try RotorPlan(places: places, tubes: 1) }
        }
    }

    @Test func theRecordSaysWhereAndHowMany() throws {
        let record = try RotorPlan(places: 8, tubes: 3).record
        #expect(record.inputs.map(\.value) == [.count(8), .count(3)])
        #expect(record.results.map(\.field) == [.tubePlaces, .balanceTubes, .balancePlaces])
        #expect(record.results[1].value == .count(1))
    }
}
