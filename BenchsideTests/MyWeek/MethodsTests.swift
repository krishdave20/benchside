import Foundation
import Testing

@testable import Benchside

@Suite struct MethodsWriterTests {
    private typealias W = WeekFixtures
    private typealias F = ProtocolFixtures
    private let writer = MethodsWriter()

    private func text(_ session: Session) -> String { writer.text(session).replacingOccurrences(of: "\u{00A0}", with: " ") }

    private func step(_ step: ProtocolStep, _ outcome: RunStep.Outcome = .done(at: F.start)) -> LogEntry.Content {
        .step(StepEvent(run: UUID(), protocolName: "Example", step: RunStep(id: UUID(), step: step, planned: step, outcome: outcome)))
    }

    @Test func valuesComeFromTheRecordWithTheirUnits() throws {
        let record = CalculationRecord(
            kind: .dilution,
            inputs: [
                RecordedItem(.stockConcentration, MassConcentration(100, .milligramsPerMilliliter)),
                RecordedItem(.finalVolume, Volume(5, .milliliters)),
            ],
            formula: "", results: [RecordedItem(.stockVolume, Volume(5, .microliters))], warnings: [])
        let words = text(try W.session([
            .calculation(LoggedCalculation(record, reagent: "ampicillin")),
            .reading(LoggedValue("annealing temperature", .temperature(Temperature(58, .celsius)))),
            step(ProtocolStep(
                name: "Spin", timer: F.minutes(10), temperature: Temperature(4, .celsius),
                speed: .rpm(RotationalSpeed(13000, .rpm)))),
        ]))
        for value in ["100 mg/mL", "5 mL", "5 µL", "ampicillin", "58 °C", "4 °C", "10 min", "\"Spin\"", "Example"] {
            #expect(words.contains(value), "\(value) in \(words)")
        }
        #expect(words.contains("[bottle not recorded]"))
        #expect(!words.contains("%") && !words.contains("week.") && !words.contains("\u{1}"))
    }

    /// Nothing was worked out from the size of a plate.
    @Test func aFilledPlateSaysWhatIsInItsWells() throws {
        var plate = PlateMap(shape: GridShape(rows: 1, columns: 3))
        plate.name = "Digest"
        plate.addSamples("control")
        try plate.layOut(copies: 3)
        for well in plate.plan { plate.toggle(well) }
        let session = try W.session([.calculation(LoggedCalculation(try #require(plate.record)))])
        let words = text(session)
        for part in ["\"Digest\"", "control", "A1 to A3"] { #expect(words.contains(part), "\(part) in \(words)") }
        #expect(!words.contains("worked out") && !words.contains("["))
        let paper = SessionPaper().paper(session).text
        #expect(paper.contains("A1 to A3"))
        #expect(!paper.contains(Copy.text("paper.formula", "")))
    }

    @Test func gapsAreMarked() throws {
        let words = text(try W.session([
            step(ProtocolStep(name: "Warm", temperature: Temperature(37, .celsius))),
            step(ProtocolStep(name: "Wait", timer: F.minutes(5))),
            step(ProtocolStep(name: "Wash"), .skipped(reason: nil, at: F.start)),
            .timer(TimerEvent(timer: UUID(), name: nil, kind: .started(F.minutes(3)))),
        ], ended: false))
        for gap in ["[time not recorded]", "[temperature not recorded]", "[reason not recorded]", "[name not recorded]", "[end not recorded]"] {
            #expect(words.contains(gap), "\(gap) in \(words)")
        }
        #expect(text(try W.session([])).contains("[nothing was recorded]"))
    }

    /// A step such as "mix" has no settings, and none are asked for.
    @Test func aPlainStepHasNoGap() throws {
        #expect(!text(try W.session([step(ProtocolStep(name: "Mix"))])).contains("["))
    }

    /// A note often ends in a full stop of its own. The sentence around it must not add a second one.
    @Test func aSentenceEndsOnce() throws {
        for (note, end) in [("Took 3 minutes.", "minutes.\""), ("Too cold?", "cold?\""), ("Took 3 minutes", "minutes\"."), ("Set it to 4.5", "4.5\".")] {
            let words = text(try W.session([W.note(note)]))
            #expect(words.hasSuffix(end), "\(words)")
        }
        let skipped = text(try W.session([step(ProtocolStep(name: "Wash"), .skipped(reason: "Ran out of time.", at: F.start))]))
        #expect(skipped.hasSuffix("Ran out of time."), "\(skipped)")
    }

    @Test func notesAreQuotedAndPlansAreLeftOut() throws {
        let words = text(try W.session([
            W.note("lane 3 is faint"), W.note("ask about lane 3", [.question]), W.note("order tips", [.toDo]),
            W.note("try 60", [.idea]), W.note("all of it", [.dump]),
        ]))
        #expect(words.contains("\"lane 3 is faint\""))
        for other in ["ask about", "order tips", "try 60", "all of it"] { #expect(!words.contains(other)) }
    }

    @Test func theTimerOfAStepIsNotToldTwice() throws {
        let timer = UUID()
        let words = text(try W.session([
            .timer(TimerEvent(timer: timer, name: "Soak", kind: .started(F.minutes(10)))),
            .timer(TimerEvent(timer: timer, name: "Soak", kind: .finished)),
            step(ProtocolStep(name: "Soak", timer: F.minutes(10), temperature: Temperature(37, .celsius))),
        ]))
        #expect(words.components(separatedBy: "10 min").count == 2, "\(words)")
    }

    @Test func aSessionInTheFirstFormatCanBeWrittenUp() throws {
        let session = try JSONDecoder().decode(Session.self, from: Data(SavedSessionTests.saved.utf8))
        let words = text(session)
        for value in ["100 mg/mL", "ampicillin", "Amp, door", "no ice", "35", "58 °C", "30 s"] { #expect(words.contains(value), "\(value)") }
        // The note in it is tagged as a question.
        #expect(!words.contains("anneal at"))
    }
}

@Suite struct WordingCheckTests {
    private let paragraph = [
        DraftSentence(pieces: [.fact("\"Step A\""), .words(" was marked done.")]),
        DraftSentence(pieces: [.words("It was set to "), .fact("37\u{00A0}°C, 10\u{00A0}min"), .words(".")]),
        DraftSentence(pieces: [.fact("\"Step B\""), .words(" was not marked done.")]),
    ]

    private func accept(_ text: String) -> String? { WordingCheck.accept(text, for: paragraph) }

    @Test func thePlainTextPasses() {
        let plain = paragraph.map(\.text).joined(separator: " ")
        #expect(accept(plain) == plain)
    }

    @Test func joiningSentencesIsFineAndFactsComeBackExactly() {
        #expect(accept("\"Step A\" was marked done and set to 37 °C, 10 min. Then \"Step B\" was not marked done.")
            == "\"Step A\" was marked done and set to 37\u{00A0}°C, 10\u{00A0}min. Then \"Step B\" was not marked done.")
    }

    @Test(arguments: [
        // Another number, unit, name or order.
        "\"Step A\" was marked done. It was set to 38 °C, 10 min. \"Step B\" was not marked done.",
        "\"Step A\" was marked done. It was set to 37 °C, 10 minutes. \"Step B\" was not marked done.",
        "\"Step A\" was marked done. It was set to 37 °F, 10 min. \"Step B\" was not marked done.",
        "\"Step C\" was marked done. It was set to 37 °C, 10 min. \"Step B\" was not marked done.",
        "\"Step B\" was marked done. It was set to 37 °C, 10 min. \"Step A\" was not marked done.",
        // Something added, left out or turned around.
        "\"Step A\" was marked done. It was set to 37 °C, 10 min. \"Step B\" was marked done.",
        "\"Step A\" was marked done. It was gently set to 37 °C, 10 min. \"Step B\" was not marked done.",
        "\"Step A\" was marked done. It was set to 37 °C, 10 min. \"Step B\" was not marked done. It took 5 min.",
        "\"Step A\" was marked done. It was set to 37 °C, 10 min.",
        "\"Step A\" was not marked done. It was set to 37 °C, 10 min. \"Step B\" was marked done.",
        "Here is the text: \"Step A\" was marked done. It was set to 37 °C, 10 min. \"Step B\" was not marked done.",
        "",
    ])
    func anythingElseIsRefused(rewrite: String) {
        #expect(accept(rewrite) == nil)
    }
}
