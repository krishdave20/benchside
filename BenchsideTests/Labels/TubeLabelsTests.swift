import Foundation
import Testing

@testable import Benchside

struct TubeLabelsTests {
    private let us = Locale(identifier: "en_US")

    @Test func aRunOfNumbersWithAName() throws {
        let caps = try TubeLabels(name: " Miniprep ", first: "1", last: "12").labels(locale: us)
        #expect(caps.count == 12 && caps.first == "Miniprep 1" && caps.last == "Miniprep 12")
        #expect(try TubeLabels(first: "7", last: "9").labels(locale: us) == ["7", "8", "9"])
        #expect(try TubeLabels(name: "A", first: "3", last: "3").labels(locale: us) == ["A 3"])
    }

    @Test func nothingIsWrongBeforeTheLastNumber() throws { #expect(try TubeLabels(name: "A").labels(locale: us).isEmpty) }

    @Test(arguments: [
        ("1", "x", TubeLabels.Problem.unreadable), ("", "4", .unreadable), ("1", "2.5", .unreadable), ("-1", "4", .unreadable),
        ("5", "4", .backwards), ("1", "201", .tooMany), ("0", "999999999999999", .tooMany),
    ])
    func slipsAreSaid(first: String, last: String, problem: TubeLabels.Problem) {
        #expect(throws: problem) { try TubeLabels(name: "A", first: first, last: last).labels(locale: us) }
    }

    @Test func aFullListIsAllowed() throws {
        #expect(try TubeLabels(first: "1", last: "200").labels(locale: us).count == TubeLabels.most)
    }
}
