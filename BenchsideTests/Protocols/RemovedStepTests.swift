import Foundation
import Testing

@testable import Benchside

@Suite struct RemovedStepTests {
    private typealias Removed = RemovedStep<ProtocolStep>
    private let steps = ProtocolFixtures.content().steps

    @Test func aDeletedStepGoesBackWhereItWas() throws {
        var left = steps
        let removed = try #require(Removed.take(steps[1].id, from: &left))
        #expect(left == [steps[0], steps[2]])
        removed.putBack(into: &left)
        #expect(left == steps)
        // Twice changes nothing.
        removed.putBack(into: &left)
        #expect(left == steps)
    }

    @Test func itGoesLastIfTheListGotShorter() throws {
        var left = steps
        let removed = try #require(Removed.take(steps[2].id, from: &left))
        left.removeFirst()
        removed.putBack(into: &left)
        #expect(left == [steps[1], steps[2]])
    }

    @Test func thereMayBeNothingToDelete() {
        var left = steps
        #expect(Removed.take(UUID(), from: &left) == nil)
        #expect(left == steps)
    }
}
