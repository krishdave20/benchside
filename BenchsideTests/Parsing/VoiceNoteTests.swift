import Lexicon
import Testing

@testable import Benchside

/// Notes that start with "remember", "log this" and similar words.
@Suite struct VoiceNoteTests {
    let parser: IntentParser

    init() throws {
        parser = IntentParser(lexicon: try LabLexicon.bundled())
    }

    @Test(arguments: [
        "remember this:", "remember that", "remember", "log this:", "log that", "log a note that", "log a note",
        "make a note that", "make a note", "take a note", "add a note that", "write a note that", "write down that",
        "write this down:", "write that down:", "jot down that", "jot down", "jot this down:", "note to self",
        "note to self that", "note this down:", "note that", "record this:", "record that", "Hey Erlen, remember that",
        "can you remember that", "please log that", "REMEMBER THAT",
    ])
    func keepsTheWordsAsHeard(opening: String) {
        let text = "the Pellet was loose, 5 µL left at 4 °C."
        let result = parser.parse("\(opening) \(text)")
        #expect(result.intent == .note(text))
        #expect(result.confidence == .high)
    }

    @Test(arguments: [
        "remember this", "Remember this.", "remember that", "log this", "Log that.", "log a note", "take a note",
        "make a note", "add a note", "write this down", "jot this down", "note to self", "note this", "record this",
        "Hey Erlen, remember this", "can you take a note please", "remember this, please",
    ])
    func aBareOpeningIsAnEmptyNote(phrase: String) {
        let result = parser.parse(phrase)
        #expect(result.intent == .note(""))
        #expect(result.confidence == .high)
    }

    /// "Note" can be a misheard "no", so one word is not enough.
    @Test(arguments: ["note", "Note.", "remember"])
    func oneWordIsNotEnough(phrase: String) {
        #expect(parser.parse(phrase).intent == .unrecognized(phrase))
    }

    @Test(arguments: [
        ("remember that I need a ten minute timer", "I need a ten minute timer"),
        ("log this: how much 100x amp for 10 mL", "how much 100x amp for 10 mL"),
        ("note stop the digest timer", "stop the digest timer"),
        ("remember that remind me is broken", "remind me is broken"),
        ("log that no, make that eighty microliters", "no, make that eighty microliters"),
        ("write down that next step", "next step"),
    ])
    func nothingInsideANoteIsActedOn(phrase: String, text: String) {
        #expect(parser.parse(phrase).intent == .note(text))
    }

    /// "This" and "that" can be the start of the note.
    @Test(arguments: [
        ("remember this gel ran hot", "this gel ran hot"),
        ("remember this is the last tube", "this is the last tube"),
        ("log this 5 mL tube as empty", "this 5 mL tube as empty"),
        ("remember that was the last tube", "that was the last tube"),
        ("note, that took too long", "that took too long"),
        ("remember, this one leaks", "this one leaks"),
        ("remember this I used the old buffer", "I used the old buffer"),
        ("remember this, gel two ran hot", "gel two ran hot"),
    ])
    func keepsThisAndThatWhenTheyBelongToTheNote(phrase: String, text: String) {
        #expect(parser.parse(phrase).intent == .note(text))
    }

    @Test(arguments: [
        ("remember to autoclave the tips", "autoclave the tips"),
        ("remember to check the gel in 20 minutes", "check the gel in 20 minutes"),
    ])
    func rememberToIsANote(phrase: String, text: String) {
        #expect(parser.parse(phrase).intent == .note(text))
    }

    @Test(arguments: ["remind me to check the gel in 20 minutes", "check the gel in 20 minutes"])
    func remindersStayReminders(phrase: String) {
        guard case .remind(let reminder) = parser.parse(phrase).intent else {
            Issue.record("not a reminder")
            return
        }
        #expect(reminder.text == "check the gel")
        #expect(reminder.when != nil)
    }

    @Test func rememberMyPlaceIsStillACommand() {
        #expect(parser.parse("remember my place").intent == .command(.holdPlace))
    }

    @Test(arguments: [
        "do you remember this", "I remember that gel", "I remembered that", "log phase", "log phase cells",
        "log into the computer", "log in", "the log is full", "a two log reduction",
    ])
    func ordinaryTalkIsNotANote(phrase: String) {
        if case .note(let text) = parser.parse(phrase).intent { Issue.record("a note: \(text)") }
    }

    /// The language model cannot turn other talk into an empty note, which has no words to check.
    @Test func aRewriteIsNeverAnEmptyNote() {
        #expect(parser.accept("take a note", insteadOf: "did you see the game") == nil)
    }
}
