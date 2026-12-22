import Foundation
import Testing

@testable import Benchside

@Suite struct TimerSetTests {
    private typealias F = TimerFixtures

    private func run(_ name: String?, _ seconds: Double) throws -> TimerRun {
        try TimerRun(name: name, duration: TimeSpan(seconds, .seconds), start: F.start)
    }

    @Test func theSoonestToEndComesFirst() throws {
        var paused = try run("Paused", 5)
        paused.pause(at: F.at(1))
        let hold = try F.run(F.heldInTheMiddle)
        let set = TimerSet(runs: [paused, hold, try run("Long", 900), try run("Short", 60), try run("Done", 2)])
        #expect(set.inOrder(at: F.at(10)).map(\.name) == ["Done", "Short", "Long", "Test", "Paused"])
    }

    @Test func aNameFindsItsTimer() throws {
        let set = TimerSet(runs: [try run("sample one", 60), try run("Sample two", 60), try run("wash", 60)])
        #expect(set.find("Wash", at: F.start) == .one(set.runs[2].id))
        #expect(set.find("sample two", at: F.start) == .one(set.runs[1].id))
        #expect(set.find("two", at: F.start) == .one(set.runs[1].id))
        #expect(set.find("sample", at: F.start) == .several([set.runs[0].id, set.runs[1].id]))
        #expect(set.find("sam", at: F.start) == .none)
        #expect(set.find("", at: F.start) == .none)
    }

    @Test func aFullNameBeatsPartOfOne() throws {
        let set = TimerSet(runs: [try run("second wash", 60), try run("wash", 60)])
        #expect(set.find("wash", at: F.start) == .one(set.runs[1].id))
    }

    @Test func noNameMeansTheOnlyOneStillGoing() throws {
        var set = TimerSet(runs: [try run("a", 10), try run("b", 600)])
        #expect(set.find(nil, at: F.start) == .several(set.runs.map(\.id)))
        #expect(set.find(nil, at: F.at(20)) == .one(set.runs[1].id))
        set.remove(set.runs[1].id)
        #expect(set.find(nil, at: F.at(20)) == .none)
    }

    @Test(arguments: [(60.0, true), (61, false), (0, true)])
    func timersEndingWithinAMinuteClash(gap: Double, clashes: Bool) throws {
        let set = TimerSet(runs: [try run("b", 600 + gap), try run("a", 600)])
        let found = set.clashes(at: F.start)
        #expect(found.count == (clashes ? 1 : 0))
        if gap == 60 { #expect(found.first?.first == set.runs[1].id) }
    }

    @Test func pausedAndFinishedTimersDoNotClash() throws {
        var paused = try run("a", 600)
        paused.pause(at: F.at(1))
        #expect(TimerSet(runs: [paused, try run("b", 600)]).clashes(at: F.at(2)).isEmpty)
        #expect(TimerSet(runs: [try run("a", 5), try run("b", 6)]).clashes(at: F.at(10)).isEmpty)
    }

    @Test func aDamagedRunIsRefusedWhenRead() throws {
        let good = try JSONEncoder().encode(try F.run())
        var json = try #require(JSONSerialization.jsonObject(with: good) as? [String: Any])
        json["index"] = 99
        let badIndex = try JSONSerialization.data(withJSONObject: json)
        #expect(throws: (any Error).self) { try JSONDecoder().decode(TimerRun.self, from: badIndex) }
        json["index"] = 0
        json["program"] = ["stages": [["steps": [["name": "Step one"]], "repeats": 0]]]
        let badProgram = try JSONSerialization.data(withJSONObject: json)
        #expect(throws: (any Error).self) { try JSONDecoder().decode(TimerRun.self, from: badProgram) }
    }
}
