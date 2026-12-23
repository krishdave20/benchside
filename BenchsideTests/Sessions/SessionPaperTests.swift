import CoreGraphics
import Foundation
import Testing
import UIKit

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

    /// One number to a cell, as a computer writes it, so a formula works wherever the phone is from.
    @Test func theSpreadsheetHasEveryNumberAlone() throws {
        let record = CalculationRecord(
            kind: .dilution,
            inputs: [
                RecordedItem(.stockConcentration, MassConcentration(100, .milligramsPerMilliliter)),
                RecordedItem(.finalVolume, Volume(5, .milliliters)),
            ],
            formula: "C1V1 = C2V2", results: [RecordedItem(.stockVolume, Volume(5.12345, .microliters), isEstimate: true)], warnings: [])
        let table = SessionTable().table(try W.session([
            .calculation(LoggedCalculation(record, reagent: "ampicillin")),
            .reading(LoggedValue("annealing temperature", .temperature(Temperature(58.5, .celsius)))),
            W.note("=2+2, \"faint\"\nlane 3"), W.note("so tired", [.dump]),
        ]))
        #expect(table.rows.allSatisfy { $0.count == 7 })
        #expect(table.rows.map { Array($0[4...5]) } == [
            ["Number", "Unit"], ["100", "mg/mL"], ["5", "mL"], ["5.12345", "µL"], ["58.5", "°C"], ["", ""],
        ])
        #expect(table.rows[3][6].isEmpty == false)
        #expect(table.rows[1][0].wholeMatch(of: /\d{4}-\d\d-\d\d/) != nil && table.rows[1][1].wholeMatch(of: /\d\d:\d\d/) != nil)
        // Not worked out as a formula, and still one cell.
        #expect(table.csv.contains("\" =2+2, \"\"faint\"\"\nlane 3\""))
        #expect(!table.csv.contains("so tired") && !table.csv.contains("table."))
    }

    /// Two in the morning in Greenwich is still the evening before in Chicago.
    @Test func aLateEntryStaysOnItsDay() throws {
        let date = Date(timeIntervalSince1970: 1_798_077_600)
        #expect(SessionTable.when(date, in: try #require(TimeZone(identifier: "UTC"))) == ["2026-12-24", "02:00"])
        #expect(SessionTable.when(date, in: try #require(TimeZone(identifier: "America/Chicago"))) == ["2026-12-23", "20:00"])
    }

    @MainActor @Test func aCopiedPageHasItsHeadings() throws {
        let page = SessionPaper().paper(try W.session([W.note("5 < 6 & *rising*")]))
        #expect(page.markdown.hasPrefix("# ") && page.markdown.contains("\n## "))
        #expect(page.markdown.contains("5 < 6 & *rising*"))
        #expect(page.html.contains("<h2>") && page.html.contains("5 &lt; 6 &amp; *rising*"))
        let board = UIPasteboard.withUniqueName()
        page.copy(to: board)
        #expect(board.string == page.markdown)
        #expect(board.data(forPasteboardType: "public.html") == Data(page.html.utf8))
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
