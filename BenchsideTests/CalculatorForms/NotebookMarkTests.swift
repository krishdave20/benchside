import Foundation
import Lexicon
import Testing

@testable import Benchside

@MainActor @Suite struct NotebookMarkTests {
    private let us = Locale(identifier: "en_US")
    private let sessions = FakeItemStore<Session>()
    private let notes = FakeItemStore<LogEntry>()
    private let lexicon: LabLexicon

    init() throws { lexicon = try LabLexicon.bundled() }

    private func log() -> SessionLog { SessionLog(sessions: sessions, notes: notes, now: { TimerFixtures.start }) }

    private func answer(_ form: CalculatorForm) -> LoggedCalculation? {
        form.logged(form.outcome(lexicon: lexicon, locale: us))
    }

    private func dilution(volume: String) -> CalculatorForm {
        var form = CalculatorForm(.dilution)
        form.setText("100", for: .stockConcentration)
        form.setText("1", for: .targetConcentration)
        form.setText(volume, for: .finalVolume)
        return form
    }

    /// 1 × 10 mL / 100 = 100 µL
    @Test func aFinishedAnswerIsSavedOnceWithItsNumbers() throws {
        let log = log()
        log.start()
        var kept = NotebookMark()
        let made = answer(dilution(volume: "10"))
        let (first, second) = (kept.finish(made, in: log), kept.finish(made, in: log))
        #expect(first && !second)
        #expect(log.current?.entries.count == 1)
        guard case .calculation(let saved) = sessions.saved.first?.entries.first?.content else {
            Issue.record("nothing saved")
            return
        }
        #expect(saved.record.inputs.map(\.field) == [.stockConcentration, .targetConcentration, .finalVolume])
        let volume = try #require(saved.record.results.first?.value.quantity as? Volume)
        #expect(close(volume, Volume(100, .microliters)))
        #expect(saved.bottle == nil)
    }

    @Test func aDifferentAnswerIsANewEntry() {
        let log = log()
        log.start()
        var kept = NotebookMark()
        for volume in ["10", "20", "20"] { kept.finish(answer(dilution(volume: volume)), in: log) }
        #expect(log.current?.entries.count == 2)
    }

    @Test func aHalfFilledFormIsNoAnswer() {
        let log = log()
        log.start()
        var kept = NotebookMark()
        #expect(answer(dilution(volume: "")) == nil)
        let isSaved = kept.finish(answer(dilution(volume: "")), in: log)
        #expect(!isSaved)
        #expect(log.current?.entries.isEmpty == true)
    }

    @Test func theBottleGoesInWithItsID() throws {
        let kan = Stock(name: "Kan", concentration: try LabelConcentration(50, .milligramsPerMilliliter))
        var form = CalculatorForm(.antibiotic)
        form.pick("kanamycin")
        form.setText("250", for: .finalVolume)
        let isUsed = form.use(kan, locale: us)
        #expect(isUsed)
        let made = try #require(answer(form))
        #expect(made.bottle == .init(id: kan.id, name: "Kan"))
        #expect(made.reagent == "kanamycin")
        form.setText("60", for: .stockConcentration)
        #expect(try #require(answer(form)).bottle == nil)
    }

    // MARK: Outside a session

    @Test func outsideASessionOnlyKeepThisSaves() throws {
        let log = log()
        var kept = NotebookMark()
        let made = try #require(answer(dilution(volume: "10")))
        let isSavedByItself = kept.finish(made, in: log)
        #expect(!isSavedByItself && !kept.holds(made))
        #expect(notes.saved.isEmpty)
        let (first, second) = (kept.keep(made, in: log), kept.keep(made, in: log))
        #expect(first && !second)
        #expect(kept.holds(made))
        #expect(notes.saved.map(\.content) == [.calculation(made)])
        #expect(log.notes.count == 1)
        #expect(sessions.saved.isEmpty)
        // Leaving the page after a session has started does not write it down again.
        log.start()
        let again = kept.finish(made, in: log)
        #expect(!again && log.current?.entries.isEmpty == true)
    }

    @Test func aKeptCalculationCanBeDeletedAndPutBack() throws {
        let log = log()
        log.keep(try #require(answer(dilution(volume: "10"))))
        let id = try #require(log.notes.first?.id)
        #expect(log.remove(id))
        #expect(notes.saved.isEmpty)
        log.undoRemove()
        #expect(log.notes.map(\.id) == [id])
    }

    @Test func aNumberThatCannotBeSavedIsRefused() {
        let log = log()
        let bad = CalculationRecord(
            kind: .dilution, inputs: [], formula: "", results: [RecordedItem(.volume, Volume(.infinity, .liters))], warnings: [])
        #expect(!log.keep(LoggedCalculation(bad)))
        #expect(!log.isNotSaved)
    }
}
