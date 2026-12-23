import Foundation
import Testing

@testable import Benchside

@Suite struct RecapTests {
    private typealias W = WeekFixtures
    private typealias F = ProtocolFixtures

    private func recap(_ session: Session) -> Recap {
        let (since, until) = (F.at(-86400), F.at(86400))
        let notes = session.entries.filter(\.isNote)
        return Recap(
            MeetingMaterial(sessions: [session], notes: notes, runs: [], since: since, until: until) { NoteMark(id: $0) },
            gaps: RecordGap.find(sessions: [session], runs: [], since: since, until: until), sessions: [session], text: MyWeekText())
    }

    private func text(_ recap: Recap, without: Set<String> = []) -> String {
        recap.paper(title: "Title", subtitle: "", without: without).text
    }

    @Test func itHasTheWordsThatWereWrittenAndNoBrainDump() throws {
        let words = text(recap(try W.session([
            W.step("Wash"), W.note("lane 3 is faint"), W.note("order tips", [.toDo]), W.note("so tired", [.dump]),
        ])))
        #expect(words.contains("lane 3 is faint"))
        #expect(words.contains("order tips"))
        #expect(!words.contains("so tired"))
        #expect(!words.contains("recap.") && !words.contains("week."))
    }

    @Test func aProtocolFinishedWithoutASessionIsInItOnce() throws {
        var item = FollowedRun(run: try F.run())
        try item.run.next(at: F.at(10))
        func words(_ item: FollowedRun, _ sessions: [Session] = [], since: Date = F.at(-86400)) -> String {
            let material = MeetingMaterial(sessions: sessions, notes: [], runs: [item], since: since, until: F.at(86400)) { NoteMark(id: $0) }
            return material.items(in: .did).map { MeetingText().words($0) }.joined(separator: "\n")
        }
        #expect(words(item) == "")
        try item.run.end(at: F.at(20))
        #expect(words(item).hasSuffix("Example, 1 of 3 steps done, 2 steps not done"))
        #expect(words(item, since: F.at(30)) == "")
        let session = try W.session([W.step("Step A", run: item.id)])
        #expect(words(item, [session]).components(separatedBy: "Example").count == 2)
        // The session was before the days that count, and the end was not.
        let old = try W.session([W.step("Step A", run: item.id)], start: F.at(-9 * 86400))
        #expect(words(item, [old]).hasSuffix("2 steps not done"))
        // Opened and closed again.
        var empty = FollowedRun(run: try F.run())
        try empty.run.end(at: F.at(20))
        #expect(words(empty) == "")
    }

    @Test func gapsAreMarkedAndCanBeLeftOut() throws {
        let recap = recap(try W.session([W.step("Wash", .skipped(reason: nil, at: F.start)), W.note("done early")]))
        let gaps = try #require(recap.parts.first { $0.id == "gaps" })
        #expect(gaps.lines.count == 1)
        #expect(text(recap).contains(Copy.text("recap.gaps")))
        #expect(!text(recap, without: Set(gaps.lines.map(\.id))).contains(Copy.text("recap.gaps")))
    }

    @Test func everyLineHasItsOwnId() throws {
        let recap = recap(try W.session([W.note("same"), W.note("same"), W.step("Wash")]))
        let ids = recap.parts.flatMap(\.lines).map(\.id)
        #expect(Set(ids).count == ids.count)
    }
}
