import Lexicon
import Testing

@testable import Benchside

@Suite struct IntentParserTests {
    static let phrases = (try? PhraseFixture.load("phrases")) ?? []
    let parser: IntentParser

    init() throws {
        parser = IntentParser(lexicon: try LabLexicon.bundled())
    }

    @Test(arguments: phrases) func phrase(fixture: PhraseFixture) {
        let problems = fixture.problems(with: parser.parse(fixture.phrase))
        #expect(problems.isEmpty, "\(fixture.phrase): \(problems.joined(separator: "; "))")
    }

    @Test func fixturesCoverEveryIntent() {
        #expect(Self.phrases.count >= 150)
        let covered = Set(Self.phrases.map(\.intent))
        #expect(covered == [
            "startTimer", "startNamedTimer", "calculate", "note", "correct", "command", "startProtocol",
            "timeLeft", "stopTimer", "pauseTimer", "resumeTimer", "repeatCalculation", "remind", "unrecognized", "jot", "readQuestions", "lookUp",
        ])
        let commands = Set(Self.phrases.compactMap { $0.expect["command"] })
        #expect(commands == Set(RunCommand.allCases.map(\.rawValue)))
    }

    /// The promise the app relies on: a complete request can be run, an incomplete one says what
    /// to ask for and is never high confidence.
    @Test(arguments: phrases.filter { $0.intent == "calculate" })
    func requestsAreEitherRunnableOrSayWhy(fixture: PhraseFixture) throws {
        let result = parser.parse(fixture.phrase)
        guard case .calculate(let request) = result.intent else {
            Issue.record("not a calculation")
            return
        }
        if let inputs = request.inputs {
            #expect(request.missing.isEmpty)
            #expect(try inputs.run().kind == request.kind)
        } else {
            #expect(!request.missing.isEmpty)
            #expect(result.confidence == .low)
        }
    }

    @Test func ambiguousUnitsListTheCandidates() {
        let result = parser.parse("calculate fifty mikes of amp at a hundred mikes per mil")
        let candidates = result.issues.compactMap { issue -> [RecordedValue]? in
            guard case .ambiguousUnit(_, let candidates) = issue else { return nil }
            return candidates
        }.first
        #expect(candidates?.count == 2)
        #expect(candidates?.contains { if case .volume = $0 { true } else { false } } == true)
        #expect(candidates?.contains { if case .mass = $0 { true } else { false } } == true)
    }

    @Test func aMishearingNamesBothWords() {
        let result = parser.parse("how much 1000x can for 500 mils")
        #expect(result.issues.contains(.possibleMishearing(heard: "can", meant: "kanamycin")))
    }

    @Test func theResultOfAPhraseIsRight() throws {
        guard case .calculate(let request) = parser.parse("how much hundred-x amp for ten mils").intent,
            let record = try request.inputs?.run()
        else {
            Issue.record("not runnable")
            return
        }
        // 10 mL / 100 = 100 uL
        guard case .volume(let volume)? = record.results.first?.value else {
            Issue.record("no volume")
            return
        }
        #expect(close(volume, Volume(100, .microliters)))
    }

    @Test func impossibleRequestsAreLeftToTheCalculator() throws {
        guard case .calculate(let request) = parser.parse("dilute 1 mM to 5 mM in 10 mL").intent else {
            Issue.record("not a calculation")
            return
        }
        let inputs = try #require(request.inputs)
        #expect(throws: CalculationError.targetExceedsStock) { try inputs.run() }
    }

    // MARK: Answers to "what is missing?"

    private func request(_ phrase: String) throws -> CalculationRequest {
        guard case .calculate(let request) = parser.parse(phrase).intent else {
            throw CalculationError.sequenceTooShort
        }
        return request
    }

    @Test(arguments: [
        ("how much kan for ten mils", "fifty migs per mil"),
        ("how much tris for 500 mils of one molar", "tris base"),
        ("how much tris for 500 mils of one molar", "hydrochloride"),
        ("how much for 100 mils of 5 percent", "weight per volume"),
        ("convert 13k rpm to rcf", "8.4 cm"),
        ("how much agarose for a one point five percent gel", "sixty mils"),
        ("split 8 mils one to four", "12 mL"),
    ])
    func anAnswerCompletesTheRequest(phrase: String, answer: String) throws {
        let updated = try #require(parser.answer(answer, to: request(phrase)))
        #expect(updated.missing.isEmpty)
        #expect(throws: Never.self) { try updated.inputs?.run() }
        #expect(updated.inputs != nil)
    }

    @Test(arguments: [
        ("how much kan for ten mils", "ten minutes"), ("how much kan for ten mils", "fifty"),
        ("convert 13k rpm to rcf", "8.4 mL"), ("how much tris for 500 mils of one molar", "sulfate"),
        ("how much kan for ten mils", "I don't know"),
    ])
    func anAnswerOfTheWrongKindIsRefused(phrase: String, answer: String) throws {
        #expect(parser.answer(answer, to: try request(phrase)) == nil)
    }

    /// Shouted commands are looked up before anything else is parsed.
    @Test func parsingIsFastEnoughToFeelInstant() {
        let start = ContinuousClock.now
        for _ in 0..<100 { _ = parser.parse("next") }
        #expect(ContinuousClock.now - start < .seconds(1))
    }
}
