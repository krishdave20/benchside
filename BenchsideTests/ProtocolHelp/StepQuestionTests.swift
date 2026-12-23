import Foundation
import Lexicon
import Testing

@testable import Benchside

/// Which questions are about the step on screen. The numbers are digits already.
@Suite struct StepQuestionTests {
    @Test(arguments: [
        ("how long", .howLong(about: [])),
        ("How long do I leave it?", .howLong(about: [])),
        ("how long is the wash", .howLong(about: ["wash"])),
        ("what temperature", .temperature(about: [])),
        ("what's the temperature for the kettle", .temperature(about: ["kettle"])),
        ("how hot should it be", .temperature(about: [])),
        ("how fast", .speed(about: [])),
        ("what speed is the spin", .speed(about: ["spin"])),
        ("how much of the milk do I add", .howMuch(of: ["milk"])),
        ("how many tea bags", .howMuch(of: ["tea", "bags"])),
        ("what do I need", .needs(thisStep: false)),
        ("what do I need for this step", .needs(thisStep: true)),
        ("which step has the lemon", .stepWith(["lemon"])),
        ("how many steps are left", .stepsLeft),
        ("how many steps left", .stepsLeft),
        ("start the 20 minute one", .start(TimeSpan(20, .minutes))),
        ("the 20 minute one please", .start(TimeSpan(20, .minutes))),
        ("30 minutes", .start(TimeSpan(30, .minutes))),
        ("start the one hour timer", .start(TimeSpan(1, .hours))),
    ] as [(String, StepQuestion)])
    func reads(_ said: String, _ expected: StepQuestion) { #expect(StepQuestion(said) == expected) }

    /// These belong to a timer, a calculation, the notebook or nobody.
    @Test(arguments: [
        "how long left", "how long is left on the wash timer", "how long until lunch", "how much carb for 50 mL", "how much time is left",
        "what do I need to ask my PI", "which step is next", "add 20 minutes to the timer", "start a 20 minute timer for the wash",
        "note it took 20 minutes", "how is it going", "next",
    ])
    func leavesTheRest(_ said: String) { #expect(StepQuestion(said) == nil) }

    @Test func onlyEndingsMayDiffer() {
        #expect(WordMatch(words: ["wash"]).fits("Washing the cups"))
        #expect(!WordMatch(words: ["wash", "blue"]).fits("Washing the cups"))
        #expect(!WordMatch(words: ["tea"]).fits("Steam it") && !WordMatch(words: []).fits("Steam it"))
    }

    /// The model can point at a sentence and nothing more.
    @Test(arguments: [("2", 1), (" 1. ", 0), ("0", nil), ("4", nil), ("20 minutes", nil), ("", nil), ("-1", nil)] as [(String, Int?)])
    func theModelOnlyPoints(_ answer: String, _ index: Int?) { #expect(SentenceGuide.index(answer, of: 3) == index) }
}
