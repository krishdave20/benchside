import CoreGraphics
import Foundation
import Testing

@testable import Benchside

@Suite struct SessionPaperTests {
    private typealias W = WeekFixtures
    private typealias F = ProtocolFixtures

    private func text(_ session: Session) -> String {
        SessionPaper().paper(session).text.replacingOccurrences(of: "\u{00A0}", with: " ")
    }

    @Test func everyNumberIsThereAsRecorded() throws {
        let record = CalculationRecord(
            kind: .dilution,
            inputs: [
                RecordedItem(.stockConcentration, MassConcentration(100, .milligramsPerMilliliter)),
                RecordedItem(.finalVolume, Volume(5, .milliliters)),
            ],
            formula: "C1V1 = C2V2", results: [RecordedItem(.stockVolume, Volume(5.12345, .microliters))], warnings: [])
        let warm = ProtocolStep(name: "Warm", timer: F.minutes(10), temperature: Temperature(37, .celsius))
        let words = text(try W.session([
            .calculation(LoggedCalculation(record, reagent: "ampicillin")),
            .reading(LoggedValue("annealing temperature", .temperature(Temperature(58.5, .celsius)))),
            .step(StepEvent(
                run: UUID(), protocolName: "Example",
                step: RunStep(id: UUID(), step: warm, planned: warm, outcome: .skipped(reason: "no block", at: F.start)))),
        ]))
        // The screen would round the result to 5.123.
        for value in ["100 mg/mL", "5 mL", "5.12345 µL", "C1V1 = C2V2", "ampicillin", "58.5 °C", "37 °C", "10 min", "no block"] {
            #expect(words.contains(value), "\(value) in \(words)")
        }
        #expect(!words.contains("paper.") && !words.contains("%"))
    }

    @Test func aBrainDumpStaysPrivate() throws {
        let session = try W.session([W.note("lane 3 is faint"), W.note("so tired", [.dump])])
        #expect(text(session).contains("lane 3 is faint"))
        #expect(!text(session).contains("so tired"))
        #expect(SessionPaper.leftOut(session) == 1)
    }

    @Test func aNoteFromALaterDaySaysWhichDay() throws {
        var session = try W.session([W.note("on the day")])
        let later = F.start.addingTimeInterval(3 * 86400)
        try session.add(LogEntry(W.note("colonies today"), at: later))
        let day = later.formatted(.dateTime.weekday().day().month().hour().minute())
        #expect(SessionPaper().paper(session).parts.last?.heading?.contains(day) == true)
    }

    @Test func aLongSessionBecomesSeveralPages() throws {
        let session = try W.session((1...150).map { W.note("Line \($0)") })
        let data = try #require(SessionPaper().paper(session).pdf())
        let file = try #require(CGDataProvider(data: data as CFData).flatMap { CGPDFDocument($0) })
        #expect(file.numberOfPages > 1)
    }

    @MainActor @Test func aNoteCanBeAddedToAPastSession() throws {
        let log = SessionLog(sessions: nil, notes: nil, now: { F.start })
        log.start()
        let id = try #require(log.end()?.id)
        log.start()
        #expect(log.writeNote("forgot this", in: id) != nil)
        #expect(log[id]?.entries.map(\.note?.text) == ["forgot this"])
        #expect(log.current?.entries.isEmpty == true)
    }

    @Test func aComparedNumberKeepsItsUnit() {
        func warm(_ degrees: Double) -> LogEntry.Content { .reading(LoggedValue("Anneal", .temperature(Temperature(degrees, .celsius)))) }
        let rows = CompareText().rows(.init(subject: .reading("anneal"), earlier: [warm(58)], later: [warm(60)]))
        #expect(rows == [.init(title: "Anneal", then: "58\u{00A0}°C", now: "60\u{00A0}°C")])
        #expect(CompareText().rows(.init(subject: .reading("anneal"), earlier: [warm(58)], later: [warm(58)])).isEmpty)
    }
}
