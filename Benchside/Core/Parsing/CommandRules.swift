/// Run commands. Only a whole phrase counts, and it is a single dictionary lookup.
enum CommandRules {
    private static let phrases: [RunCommand: [String]] = [
        .next: ["next", "next step", "next one", "go to the next step", "move on", "go to next", "done with this step", "i'm done with this step", "i finished this step", "this step is done"],
        .back: ["back", "go back", "previous", "previous step", "go back a step", "go back one step", "back up", "back one"],
        .repeatStep: [
            "repeat", "repeat that", "repeat it", "repeat this", "say that again", "say it again", "say again",
            "read that again", "one more time",
        ],
        .skip: ["skip", "skip this", "skip that", "skip it", "skip step", "skip this step", "skip that step", "skip this one", "skip the step"],
        .reopen: [
            "i didn't do that", "i didn't do that step", "i didn't do that one", "i haven't done that", "i haven't done that yet",
            "go back i didn't do that", "go back i didn't do that step", "go back i haven't done that", "wait i didn't do that",
            "undo that step", "mark that as not done",
        ],
        .readStep: [
            "read me the step", "read the step", "read this step", "read me this step", "read it to me", "read it out",
            "read the step again", "repeat step", "repeat that step", "repeat this step", "repeat the step", "what's this step",
            "what is this step", "what do i do", "what do i do here", "what does this step say",
            "what should i do", "what should i do now", "what do i do now", "what now", "now what",
        ],
        .stepTime: [
            "how long is this step", "how long is the step", "how long does this step take", "how long is this one",
            "how long does this take", "how long for this step",
        ],
        .stepTimer: [
            "start the timer", "start timer", "start this timer", "start its timer", "start the step timer",
            "start the timer for this step", "start a timer for this step", "start the timer please",
        ],
        .workOut: [
            "work it out", "work this out", "work that out", "help me work it out", "help me with the math", "help with the math",
            "do the math", "do the math for me", "help me calculate", "help me calculate this", "calculate it", "calculate this",
        ],
        .finishRun: [
            "finish the protocol", "finish this protocol", "finish protocol", "end the protocol", "end this protocol",
            "i'm done with the protocol", "i'm done with this protocol", "the protocol is done",
        ],
        .quiet: ["quiet", "be quiet", "not now", "stop talking", "shush", "shh", "hush", "shut up", "quiet please", "leave me alone"],
        .pause: ["pause", "pause that", "pause it", "hold on"],
        .resume: ["resume", "unpause"],
        .goOn: ["go on", "continue", "keep going", "carry on", "and then", "read on", "the rest"],
        .gotIt: ["got it", "okay", "ok", "thanks", "thank you", "okay thanks", "ok thanks", "got it thanks", "understood", "all right", "alright"],
        .redo: ["redo", "redo this step", "redo that step", "redo the step", "redo this", "redo that", "redo step", "do that again", "do it again"],
        .count: ["count", "count one", "add one", "plus one", "tally"],
        .undo: ["undo", "undo that", "undo it", "take that back", "scratch that", "delete that", "oops", "whoops", "oopsie", "my bad", "oops my bad", "no not that", "nope not that"],
        .whereWasI: ["where was i", "where am i", "where were we", "where are we", "what step am i on", "which step am i on", "what step was i on"],
        .whatsNext: ["what's next", "whats next", "what is next", "what comes next", "what's the next step", "what is the next step", "what do i do next", "what should i do next"],
        .holdPlace: ["hold my place", "save my place", "keep my place", "remember my place"],
        .lastEntry: ["what did i just add", "what did i add", "what did i add last", "what did i just do", "what was the last thing i added", "what did i last add"],
        .finishTime: ["if i start now when am i done", "if i start now when will i be done", "when am i done", "when will i be done", "when will this be done", "when do i finish", "if i start now when do i finish"],
        .wentWrong: ["something went wrong", "that went wrong", "it went wrong", "i made a mistake", "i messed up"],
        .confirm: ["yes", "yeah", "yep", "yup", "correct", "confirm", "that's right", "thats right", "that is right", "go ahead", "yea", "ya", "mhm", "yes please", "do it"],
        .reject: ["no", "nope", "nah", "no thanks", "no thank you", "nah thanks", "wrong", "that's wrong", "thats wrong", "that is wrong", "that's not right", "incorrect", "neither", "neither one", "neither of them"],
        .cancel: ["stop", "stop it", "stop that", "cancel", "cancel that", "never mind", "nevermind", "forget it", "forget that"],
    ]

    private static let lookup = Dictionary(
        phrases.flatMap { command, phrases in phrases.map { (plain($0), command) } }, uniquingKeysWith: { a, _ in a })

    /// "Whats this step", the way it is typed.
    private static func plain(_ phrase: String) -> String { phrase.filter { $0 != "'" && $0 != "\u{2019}" } }

    /// "Okay" and "um" are left out of every sentence, so nothing is left when they are all of it.
    static func isFiller(_ transcript: String) -> Bool {
        Tokenizer.tokens(in: transcript).map(\.word).filter { $0.contains { $0.isLetter || $0.isNumber } }.allSatisfy(fillers.contains)
    }

    private static let fillers: Set = [
        "ok", "okay", "um", "umm", "uh", "uhh", "uhhh", "er", "erm", "hm", "hmm", "hmmm", "mm", "mmm", "ah", "ahh", "oh", "so", "well", "cool", "nice", "great", "perfect", "sweet",
    ]

    static func parse(_ utterance: Utterance) -> Utterance.Result? {
        // As it was said first: "now" is left out below, and "not now" needs it.
        if let command = lookup[plain(utterance.words.joined(separator: " "))] { return (.command(command), []) }
        let words = utterance.trimmed.map(\.word)
        if let command = lookup[plain(words.joined(separator: " "))] { return (.command(command), []) }
        // "Next next" may be one shout and its echo, or two steps. Skipping a step by
        // accident is worse than asking.
        for length in 1...3 where words.count > length && words.count.isMultiple(of: length) {
            let phrase = Array(words.prefix(length))
            let repeats = words.count / length
            guard Array(repeatElement(phrase, count: repeats).joined()) == words else { continue }
            let text = phrase.joined(separator: " ")
            if let command = lookup[plain(text)] { return (.command(command), [.repeatedWord(text)]) }
        }
        return nil
    }
}
