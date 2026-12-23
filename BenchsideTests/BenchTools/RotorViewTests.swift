import Foundation
import Testing

@testable import Benchside

@MainActor @Suite struct RotorViewTests {
    private let us = Locale(identifier: "en_US")

    @Test func nothingIsAssumed() {
        #expect(RotorView.outcome(places: "24", tubes: "", locale: us) == .incomplete)
        #expect(RotorView.outcome(places: "", tubes: "3", locale: us) == .incomplete)
        #expect(RotorView.outcome(places: "24", tubes: "3.5", locale: us) == .unreadable(.tubes))
        #expect(RotorView.outcome(places: "24", tubes: "0", locale: us) == .refused(.noTubes))
    }

    @Test func itSaysHowManyBalanceTubesToAdd() throws {
        #expect(try RotorView.words(RotorPlan(places: 24, tubes: 6)) == Copy.text("rotor.balanced"))
        #expect(try RotorView.words(RotorPlan(places: 8, tubes: 3)) == Copy.text("rotor.add.one", "3"))
        #expect(try RotorView.words(RotorPlan(places: 5, tubes: 2)) == Copy.text("rotor.add.other", "2", "3"))
        for problem in [RotorPlan.Problem.places(2...48), .noTubes, .tooMany(places: 6), .noLayout] {
            #expect(!RotorView.words(problem).hasPrefix("rotor."))
        }
    }
}
