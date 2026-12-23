import Foundation
import Testing

@testable import Benchside

/// What the app had written to the phone before files, several timers and materials came along. These
/// lines stay as they are, so that a change to the types that would lose someone's work fails here.
@Suite struct OlderSavesTests {
    private static let step = #"{"id":"6E1B0C52-0000-4000-8000-000000000001","name":"Step A","notes":"Note","timer":{"stages":[{"repeats":1,"steps":[{"duration":{"baseValue":300}}]}]},"temperature":{"baseValue":4},"speed":{"force":{"_0":{"baseValue":500}}}}"#
    private static let program = #"{"id":"6E1B0C52-0000-4000-8000-000000000002","name":"Step B","notes":"","timer":{"stages":[{"repeats":3,"steps":[{"name":"one","temperature":{"baseValue":20},"duration":{"baseValue":5}},{}]}]}}"#
    private static let content = #"{"name":"Example","notes":"","materials":[],"steps":[\#(step),\#(program)]}"#
    private static let saved = #"{"bench":{"id":"6E1B0C52-0000-4000-8000-000000000003","content":\#(content),"version":2},"isFavorite":true}"#
    private static let run = #"{"run":{"id":"6E1B0C52-0000-4000-8000-000000000004","protocolID":"6E1B0C52-0000-4000-8000-000000000003","startedVersion":2,"original":\#(content),"startedAt":800000000,"steps":[{"id":"6E1B0C52-0000-4000-8000-000000000005","step":\#(step),"planned":\#(step),"outcome":{"done":{"at":800000300}},"isRepeat":false},{"id":"6E1B0C52-0000-4000-8000-000000000006","step":\#(program),"planned":\#(program),"outcome":{"pending":{}},"isRepeat":false}],"changes":[{"kind":{"noted":{"step":"6E1B0C52-0000-4000-8000-000000000005","_1":"Tube cracked"}},"at":800000100}],"position":1},"timers":["6E1B0C52-0000-4000-8000-000000000005","6E1B0C52-0000-4000-8000-000000000007"]}"#

    @Test func aSavedProtocolStillOpens() throws {
        let item = try JSONDecoder().decode(SavedProtocol.self, from: Data(Self.saved.utf8))
        #expect(item.isFavorite)
        #expect(item.bench.version == 2)
        #expect(item.content.steps[0].timer == ProtocolFixtures.minutes(5))
        #expect(item.content.steps[0].temperature == Temperature(4, .celsius))
        #expect(item.content.steps[0].speed == .force(CentrifugalForce(500, .timesGravity)))
        #expect(item.content.steps[1].timer?.stages[0].repeats == 3)
        #expect(item.content.steps[1].timer?.waits == nil)
        #expect(try JSONDecoder().decode(SavedProtocol.self, from: JSONEncoder().encode(item)) == item)
    }

    @Test func olderStepsAndNumbersHaveNoBottles() throws {
        let step = #"{"run":"6E1B0C52-0000-4000-8000-000000000004","protocolName":"Example","step":{"id":"6E1B0C52-0000-4000-8000-000000000005","step":\#(Self.step),"outcome":{"done":{"at":800000300}},"isRepeat":false}}"#
        #expect(try JSONDecoder().decode(StepEvent.self, from: Data(step.utf8)).bottles == nil)
        let last = #"{"run":"6E1B0C52-0000-4000-8000-000000000004","startedAt":800000000,"calculations":[],"timers":[]}"#
        let old = try JSONDecoder().decode(LastTime.self, from: Data(last.utf8))
        #expect(old.bottles == nil && old.isEmpty)
    }

    @Test func aRunUnderWayGoesOn() throws {
        var item = try JSONDecoder().decode(FollowedRun.self, from: Data(Self.run.utf8))
        #expect(item.run.current?.step.name == "Step B")
        #expect(item.run.notes(on: item.run.steps[0].id) == ["Tube cracked"])
        #expect(item.timers.count == 1)
        // Added later. An old run has no bottles, and none are made up for it.
        #expect(item.bottles == nil)
        try item.run.next(at: ProtocolFixtures.at(600))
        #expect(item.run.tally == .init(done: 2, skipped: 0, notReached: 0))
    }
}
