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
