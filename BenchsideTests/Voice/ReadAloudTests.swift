import Foundation
import Lexicon
import Testing

@testable import Benchside

/// Reading lines aloud, and the score that comes of it.
@MainActor @Suite struct ReadAloudTests {
    private let listener = FakeListener()
    private let clock = FakeClock()
    private let parser: IntentParser
    private let defaults: UserDefaults
    private let suite = "read.aloud.\(UUID().uuidString)"

    init() throws {
        parser = IntentParser(lexicon: try LabLexicon.bundled())
        defaults = try #require(UserDefaults(suiteName: suite))
    }

    private func reader() -> LineReader {
        LineReader(
            book: ReadingBook(defaults: defaults), parser: parser, listener: listener, phrases: ["kan"], names: ["western"],
            wait: { [clock] in await clock.wait($0) })
    }

    private func hear(_ text: String, on reader: LineReader) async {
        reader.read()
        await until { listener.isOpen }
        listener.hear(text, isFinal: true)
        await until { !reader.isBusy }
    }

    // MARK: The lines and the score

    /// A line he can't read would be counted against the person.
    @Test func everyLineIsUnderstoodAsWritten() {
        #expect(ReadingLines.all.count == 40 && Set(ReadingLines.all).count == 40)
        for line in ReadingLines.all { #expect(parser.check(line, heard: [[line], [line]]) == .right, "\(line)") }
    }

    @Test func eachResult() {
        let line = "How much kan for ten mils"
        #expect(parser.check(line, heard: [["how much kan for 10 mL"], ["How much Kan for ten mils?"]]) == .right)
        #expect(parser.check(line, heard: [["how much kan for 10 mL"], ["how much can for tennis"]]) == .asked, "only one heard it")
        #expect(parser.check(line, heard: [["purple elephants"], ["purple elephants"]]) == .caught)
        #expect(parser.check(line, heard: [["how much kan for 50 mL"], ["how much kan for 50 mL"]]) == .caught, "asks for the stock first")
        let timer = "Start a ten minute timer for the heat shock", other = "start a 12 minute timer for the heat shock"
        #expect(parser.check(timer, heard: [[other], [other]]) == .wrong)
        #expect(parser.check(line, heard: []) == .caught)
    }

    @Test func aNoteNeedsEveryWordButNoCommas() {
        let line = "Note I spilled some of the lysate"
        #expect(parser.check(line, heard: [["Note, I spilled some of the lysate."]]) == .right)
        #expect(parser.check(line, heard: [["Note I spill some of the lysate"]]) == .wrong)
    }

    // MARK: One line at a time

    @Test func aLineIsHeardScoredAndLeftBehind() async {
        let reader = reader()
        #expect(reader.number == 1)
        await hear("how much kan for ten mils", on: reader)
        #expect(reader.state == .heard(.right, words: "how much kan for ten mils") && reader.number == 1)
        #expect(listener.phrases == ["kan", "western"], "the same hints as for a real request")
        reader.next()
        #expect(reader.number == 2 && reader.state == .ready)
        #expect(reader.score(in: .quiet).total == 1 && reader.score(in: .noisy).total == 0)
    }

    @Test func readingAgainReplacesTheFirstTry() async {
        let reader = reader()
        await hear("purple elephants", on: reader)
        #expect(reader.score(in: .quiet)[.caught] == 1)
        await hear("how much kan for ten mils", on: reader)
        #expect(reader.score(in: .quiet)[.right] == 1 && reader.score(in: .quiet).total == 1)
    }

    @Test func skippingKeepsNothingAndCanBeUndone() async {
        let reader = reader()
        reader.read()
        await until { listener.isOpen }
        reader.skip()
        #expect(!listener.isOpen && reader.number == 2 && reader.book.readings.isEmpty)
        reader.bringBackSkipped()
        #expect(reader.number == 1)
    }

    @Test func stoppingClosesTheMicrophoneAndKeepsWhatWasRead() async {
        let first = reader()
        await hear("how much kan for ten mils", on: first)
        first.next()
        first.read()
        await until { listener.isOpen }
        listener.hear("how much", isFinal: false)
        await until { first.state == .listening("how much") }
        first.stop()
        #expect(!listener.isOpen && first.state == .ready && first.book.readings.count == 1)
        #expect(reader().number == 2, "goes on there next time")
    }

    @Test func aPauseEndsTheLine() async {
        let reader = reader()
        reader.read()
        await until { listener.isOpen }
        listener.hear("how much kan for ten mils", isFinal: false)
        await clock.fire(.silence)
        await until { listener.isFinishing }
        // The recognizer never sends its last words, so what is there counts.
        await clock.fire(.finalTranscript)
        await until { !reader.isBusy }
        #expect(reader.state == .heard(.right, words: "how much kan for ten mils"))
    }

    @Test func silenceAndAClosedMicrophoneAreNotMistakes() async {
        let reader = reader()
        reader.read()
        await until { listener.isOpen }
        await clock.fire(.noSpeech)
        await until { !reader.isBusy }
        #expect(reader.state == .problem(.noSpeech))
        listener.problem = .microphoneOff
        reader.read()
        await until { !reader.isBusy }
        #expect(reader.state == .problem(.microphoneOff) && reader.book.readings.isEmpty)
    }

    @Test func thePlacesAreKeptApart() async {
        let reader = reader()
        await hear("how much kan for ten mils", on: reader)
        reader.place = .noisy
        #expect(reader.number == 1)
        await hear("how much kan for fifty mils", on: reader)
        #expect(reader.score(in: .noisy)[.caught] == 1 && reader.score(in: .quiet)[.right] == 1)
    }

    // MARK: What is kept

    @Test func oneButtonDeletesEverything() async {
        let reader = reader()
        await hear("how much kan for ten mils", on: reader)
        #expect(defaults.data(forKey: ReadingBook.key) != nil)
        reader.forgetAll()
        #expect(defaults.object(forKey: ReadingBook.key) == nil && reader.book.readings.isEmpty && reader.number == 1)
    }

    /// The voice page lets go when this one opens on top of it.
    @Test func theOtherPageLettingGoLeavesTheMicrophoneHeld() {
        let flow = VoiceFlow(parser: parser, listener: listener, speaker: FakeSpeaker(), phrases: [], wait: { [clock] in await clock.wait($0) })
        flow.setHeld(true)
        flow.setHeld(true, by: .readAloud)
        flow.setHeld(false)
        #expect(flow.isHeld)
        flow.setHeld(false, by: .readAloud)
        #expect(!flow.isHeld)
    }
}
