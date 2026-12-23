import Foundation
import Testing

@testable import Benchside

@Suite struct ProtocolDifferenceTests {
    private let old = ProtocolFixtures.content()

    @Test func theSameHasNone() { #expect(old.differences(from: old).isEmpty) }

    @Test func everyKindIsFound() {
        var new = old
        let extra = ProtocolStep(name: "Step D")
        new.name = "Another name"
        new.notes = "A note"
        new.materials = [Material(name: "Cup")]
        new.steps[0].timer = ProtocolFixtures.minutes(3)
        let gone = new.steps.remove(at: 1)
        new.steps.append(extra)
        #expect(new.differences(from: old) == [
            .name(from: "Example", to: "Another name"), .notes, .materials,
            .changed(from: old.steps[0], to: new.steps[0]), .added(extra), .removed(gone),
        ])
    }

    @Test func anotherOrderIsOneDifference() {
        var new = old
        new.steps.swapAt(0, 2)
        #expect(new.differences(from: old) == [.order])
    }
}
