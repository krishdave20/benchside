import Foundation

/// Forty ordinary bench sentences to read aloud, so that a person can see how well Erlen hears them.
///
/// They cover the numbers and units that are easy to mix up. No lab, person or real protocol is in them.
enum ReadingLines {
    static let all = [
        "How much kan for ten mils",
        "How much amp for five mils",
        "How much carb for thirty mils",
        "How much hundred x chlor for ten mils",
        "How much thousand x kan for two mils",
        "How many grams of tris for fifty mils of one molar",
        "How many grams of sodium chloride for two liters of half molar",
        "How much agarose for a two percent gel thirty mils",
        "Dilute ten millimolar to one millimolar in one mil",
        "Dilute twenty micromolar to five micromolar in ten microliters",
        "Resuspend twenty nanomoles of primer at fifty micromolar",
        "Make one liter of one x TAE from ten x",
        "Make one liter of one x TBE from five x",
        "What is ten thousand RPM in g with an eleven centimeter radius",
        "Split three mils one to five",
        "Master mix for five reactions",
        "Start a ten minute timer for the heat shock",
        "Start a five minute timer for the ligation",
        "Note the supernatant and the pellet look good",
        "Remind me in ten minutes to check the lysate",
        "How much hundred x carb for ninety mils",
        "How much thousand x chlor for one hundred twenty mils",
        "How many grams of tris for seven hundred mils of two molar",
        "How much agarose for a one point five percent gel sixty mils",
        "Dilute two hundred micromolar to twenty micromolar in eighty microliters",
        "Dilute three molar to three hundred millimolar in forty mils",
        "What is eight thousand RPM in g with a twelve centimeter radius",
        "What RPM is five hundred x g with a ten centimeter radius",
        "Master mix for twelve reactions",
        "Split eight mils one to four",
        "Start a twenty five minute timer for the transfer",
        "Remind me in fifty minutes to stop the digest",
        "Note the plate had two colonies",
        "Note I spilled some of the lysate",
        "Say that again",
        "Ask my PI about the second band",
        "What is the molecular weight of glycerol",
        "What about sixty mils",
        "Resuspend twenty five nanomoles of primer at one hundred micromolar",
        "Make three hundred mils of one x TAE from fifty x",
    ]
}

/// What would have come of a line if it had been a real request.
enum LineResult: String, CaseIterable, Sendable {
    /// Understood, with nothing to ask.
    case right
    /// Understood after one yes, or after picking one of two.
    case asked
    /// It would have read back something else, or asked to hear it again. Nothing wrong gets done.
    case caught
    /// It would have gone ahead with something else.
    case wrong

    var isRight: Bool { self == .right || self == .asked }
}

extension IntentParser {
    /// Goes through the same steps as a real request: the pick between guesses, the repairs, and the
    /// choice between two. `heard` has one list for each recognizer, best first.
    func check(_ line: String, heard: [[String]], names: [String] = []) -> LineResult {
        guard let pick = pick(fromEach: heard, names: names, canRepair: true) else { return .caught }
        let parsed = parse(pick.text)
        let isMeant = means(pick.text, line)
        if case .unrecognized = parsed.intent { return .caught }
        // A question that comes even when every word is right, such as how strong the stock is, says
        // nothing about hearing.
        if isMeant { return pick.isContested || parsed.confidence != parse(line).confidence ? .asked : .right }
        guard pick.isContested || parsed.confidence != .high else { return .wrong }
        var talk = Conversation(parser: self)
        guard pick.isContested, let rival = pick.rival, talk.offerChoice(pick.text, rival) else { return .caught }
        return means(rival, line) ? .asked : .caught
    }

    /// Commas and capitals make no difference to a note. Every word does.
    private func means(_ heard: String, _ line: String) -> Bool {
        func plain(_ text: String) -> String {
            withDigits(text).lowercased().split { !$0.isLetter && !$0.isNumber }.joined(separator: " ")
        }
        return switch (parse(heard).intent, parse(line).intent) {
        case (.note(let a), .note(let b)): plain(a) == plain(b)
        case (let a, let b): a == b
        }
    }
}
