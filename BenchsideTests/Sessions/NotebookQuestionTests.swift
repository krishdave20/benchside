import Foundation
import Testing

@testable import Benchside

@Suite struct NotebookQuestionTests {
    private typealias W = WeekFixtures
    private typealias F = ProtocolFixtures

    private func anneal(_ degrees: Double) -> LogEntry.Content {
        .reading(LoggedValue("anneal temperature", .temperature(Temperature(degrees, .celsius))))
    }

    private func ask(_ text: String, _ sessions: [Session], notes: [LogEntry] = []) -> NotebookQuestion.Answer {
        NotebookQuestion(text).answer(sessions: sessions, notes: notes)
    }

    @Test func theQuestionInThePlanFindsTheNewestFirst() throws {
        let old = try W.session([anneal(58), W.note("lane 3 is faint")], start: F.at(0))
        let new = try W.session([anneal(60)], start: F.at(86400))
        let answer = ask("What annealing temp worked last time?", [old, new])
        #expect(answer.hasEveryWord)
        #expect(answer.hits.map(\.values.first?.value) == [.temperature(Temperature(60, .celsius)), .temperature(Temperature(58, .celsius))])
        #expect(answer.hits.first?.session?.id == new.id)
    }

    @Test func nothingFoundIsNothing() throws {
        let session = try W.session([W.note("lane 3 is faint")])
        #expect(ask("what buffer did I use?", [session]).hits.isEmpty)
        // Only words that every question has.
        #expect(ask("what was it?", [session]).hits.isEmpty)
        #expect(ask("", [session]).hits.isEmpty)
    }

    @Test func someOfTheWordsIsNotAllOfThem() throws {
        let answer = ask("faint gel?", [try W.session([W.note("lane 3 is faint")])])
        #expect(answer.hits.count == 1)
        #expect(!answer.hasEveryWord)
    }

    @Test func aNumberHasToBeTheSame() throws {
        let session = try W.session([W.note("plate 58 is dry")])
        #expect(ask("plate 5?", [session]).hasEveryWord == false)
        #expect(ask("plate 58?", [session]).hasEveryWord)
    }

    @Test func onlyTheValueAskedAboutIsShown() throws {
        let program = TimerProgram.single(TimeSpan(30, .seconds))
        let session = try W.session([.timer(TimerEvent(timer: UUID(), name: "Anneal", kind: .started(program))), anneal(58)])
        #expect(ask("anneal temperature?", [session]).hits.flatMap(\.values).map(\.label) == ["anneal temperature"])
    }

    @Test func aPlateIsFoundByItsNameAndItsSamples() throws {
        var plate = PlateMap(shape: GridShape(rows: 1, columns: 3))
        plate.name = "Digest"
        plate.addSamples("control")
        try plate.layOut(copies: 3)
        for well in plate.plan { plate.toggle(well) }
        let session = try W.session([.calculation(LoggedCalculation(try #require(plate.record)))])
        #expect(ask("what was in the digest plate?", [session]).hasEveryWord)
        #expect(ask("which wells had the control?", [session]).hasEveryWord)
        #expect(session.searchTexts.contains("Digest"))
    }

    @Test func aNoteInASessionIsFoundOnce() throws {
        let session = try W.session([W.note("lane 3 is faint")])
        let loose = LogEntry(W.note("faint again"), at: F.at(9))
        let answer = ask("which was faint?", [session], notes: session.entries + [loose])
        #expect(answer.total == 2)
        #expect(answer.hits.filter { $0.session == nil }.map(\.entry) == [loose])
    }

    @Test func plainWordsAreNotAQuestion() {
        #expect(!NotebookQuestion("amp plates").isQuestion)
        #expect(NotebookQuestion("which plates were dry").isQuestion)
        #expect(NotebookQuestion("amp plates?").isQuestion)
    }
}
