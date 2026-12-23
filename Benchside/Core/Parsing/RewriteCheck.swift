import Lexicon

/// Someone said a request in their own words, and a language model put it as a plain command.
/// The model is good at meaning and careless with numbers, so nothing it writes is trusted:
///
/// - Every number has to be one that was said, with the same unit.
/// - Every number that was said has to be there.
/// - A reagent has to be one that was said, or sound like something that was.
/// - A timer name, a reminder or a note may only use words that were said.
///
/// What passes goes through the normal rules, and it always needs a yes.
extension IntentParser {
    /// Nil if the command says anything the person did not.
    func accept(_ command: String, insteadOf transcript: String) -> ParsedIntent? {
        let parsed = parse(command)
        switch parsed.intent {
        // "Yes", "next" and corrections act on what is already there, so they are never guessed.
        // Things people saved have names the model has never seen. An empty note has no words to check.
        case .command, .correct, .startProtocol, .startTimer, .thing, .unrecognized, .note(""), .jot, .readQuestions, .lookUp, .startTimers, .day, .open: return nil
        case .note, .startNamedTimer, .calculate, .timeLeft, .stopTimer, .pauseTimer, .resumeTimer, .remind, .repeatCalculation: break
        }
        // The model likes to write things down. It may only when that was asked for.
        if case .note = parsed.intent, !transcript.lowercased().contains(#/\b(?:note|notes|write|remember|log|record|jot|down)\b/#) { return nil }
        let scanner = Scanner(units: UnitReader(lexicon: lexicon))
        let said = scanner.elements(Utterance(transcript).trimmed)
        let written = scanner.elements(Utterance(command).trimmed)
        // Asking what "thirteen thousand" is in g can only mean rpm.
        let asksForForce = said.contains { ["g", "force", "rcf"].contains($0.text) }
        let spoken = said.flatMap(Self.numbers)
        guard let assumed = numbersMatch(written.flatMap(Self.numbers), spoken, speedIsClear: asksForForce),
            reagentsMatch(written, said), wordsMatch(parsed.intent, said)
        else { return nil }
        return ParsedIntent(
            intent: parsed.intent, issues: parsed.issues + assumed + [.reworded], transcript: transcript)
    }

    /// The request with its numbers in digits: "half a liter" becomes "0.5 liter".
    func withDigits(_ transcript: String) -> String {
        let tokens = Tokenizer.tokens(in: transcript)
        var words: [String] = []
        var index = 0
        while index < tokens.count {
            // "One" is often not a number, as in "this one".
            if let number = NumberReader.read(tokens, at: index), number.end > index,
                tokens[index].word != "one" || number.end > index + 1
            {
                words.append(number.value == number.value.rounded() && abs(number.value) < 1e15
                    ? String(Int(number.value)) : String(number.value))
                index = number.end
            } else {
                words.append(tokens[index].text)
                index += 1
            }
        }
        return words.joined(separator: " ")
    }

    // MARK: Words

    private func wordsMatch(_ intent: Intent, _ said: [Element]) -> Bool {
        let written: String? =
            switch intent {
            case .startNamedTimer(let name, _), .timeLeft(let name), .stopTimer(let name),
                .pauseTimer(let name), .resumeTimer(let name): name
            case .remind(let reminder): reminder.text
            case .note(let text): text
            default: nil
            }
        let heard = Set(said.map(\.text).joined(separator: " ").split(separator: " "))
        return Tokenizer.tokens(in: written ?? "").allSatisfy { !$0.text.contains(where: \.isLetter) || heard.contains($0.word[...]) }
    }

    // MARK: Numbers

    /// "One to four" and "1:4" are the same two numbers.
    private static func numbers(in element: Element) -> [Element.Kind] {
        switch element.kind {
        case .word: []
        case .ratio(let a, let b): [.number(a), .number(b)]
        default: [element.kind]
        }
    }

    /// The units that had to be assumed, or nil if a number was changed, added or left out.
    private func numbersMatch(_ written: [Element.Kind], _ said: [Element.Kind], speedIsClear: Bool) -> [ParseIssue]? {
        var left = said
        var used: [Element.Kind] = []
        var issues: [ParseIssue] = []
        for number in written {
            guard let index = left.firstIndex(where: { $0.isSame(as: number, speedIsClear: speedIsClear) }) else { return nil }
            let spoken = left.remove(at: index)
            used.append(spoken)
            // "Fifty mikes" can be µL or µg. The model may pick one, but it has to be read back.
            if case .measurement(let heard) = spoken, heard.candidates.count > 1 || heard.meant != nil,
                case .measurement(let chosen) = number, let value = chosen.candidates.first
            {
                issues.append(.assumedUnit(spoken: heard.unit, value))
            }
        }
        // Said twice is fine, and so is the "one" in "this one".
        let isComplete = left.allSatisfy { extra in extra == .number(1) || used.contains { $0.isSame(as: extra) } }
        return isComplete ? issues : nil
    }

    // MARK: Reagents

    private func reagentsMatch(_ written: [Element], _ said: [Element]) -> Bool {
        let finder = ReagentFinder(lexicon: lexicon)
        func terms(_ elements: [Element]) -> Set<Term> {
            Set(elements.indices.compactMap { finder.match(elements, at: $0)?.term })
        }
        let heard = terms(said)
        let words = said.filter(\.isWord).map(\.text)
        return terms(written).subtracting(heard).allSatisfy { term in
            // Nobody says "agarose" when they are pouring a gel.
            term.canonical == "agarose" && words.contains("gel") || SoundsLike.any(of: words, term)
        }
    }
}

extension Element.Kind {
    /// The same quantity, whatever the unit was called: half a liter is 500 mL.
    fileprivate func isSame(as written: Element.Kind, speedIsClear: Bool = false) -> Bool {
        switch (self, written) {
        case (.number(let a), .number(let b)): a.isClose(to: b)
        case (.count(let a, let one), .count(let b, let other)): one == other && a.isClose(to: b)
        case (.duration(let a, _), .duration(let b, _)): a.baseValue.isClose(to: b.baseValue)
        case (.measurement(let a), .measurement(let b)):
            a.candidates.contains { one in b.candidates.contains { one.isClose(to: $0) } }
        // An optical density has one unit, and people leave it out. Any other missing unit has
        // to be asked for.
        case (.number(let a), .measurement(let b)):
            switch b.candidates.first {
            case .opticalDensity: a.isClose(to: b.number)
            case .speed: speedIsClear && a.isClose(to: b.number)
            default: false
            }
        default: false
        }
    }
}

extension Double {
    fileprivate func isClose(to other: Double) -> Bool { abs(self - other) <= 1e-9 * max(abs(self), abs(other)) }
}

extension RecordedValue {
    /// Covers the values a spoken unit can make. See `UnitMeaning`.
    fileprivate func isClose(to other: RecordedValue) -> Bool {
        switch (self, other) {
        case (.volume(let a), .volume(let b)): a.baseValue.isClose(to: b.baseValue)
        case (.mass(let a), .mass(let b)): a.baseValue.isClose(to: b.baseValue)
        case (.amount(let a), .amount(let b)): a.baseValue.isClose(to: b.baseValue)
        case (.time(let a), .time(let b)): a.baseValue.isClose(to: b.baseValue)
        case (.length(let a), .length(let b)): a.baseValue.isClose(to: b.baseValue)
        case (.massConcentration(let a), .massConcentration(let b)): a.baseValue.isClose(to: b.baseValue)
        case (.molarConcentration(let a), .molarConcentration(let b)): a.baseValue.isClose(to: b.baseValue)
        default: self == other
        }
    }
}

/// Whether a word could be a mishearing of a reagent, by how many letters differ.
enum SoundsLike {
    static func any(of words: [String], _ term: Term) -> Bool {
        let names = ([term.canonical] + term.spokenVariants).map(letters)
        // A recognizer may split one word into several: "chlor am fenicol".
        let heard = (1...4).flatMap { length in
            words.indices.dropLast(length - 1).map { letters(words[$0..<$0 + length].joined()) }
        }
        return names.contains { name in heard.contains { isClose($0, name) } }
    }

    private static func letters(_ text: String) -> [Character] { text.lowercased().filter(\.isLetter) }

    /// At least three letters, and at most two in five of them different.
    static func isClose(_ a: [Character], _ b: [Character]) -> Bool {
        let length = max(a.count, b.count)
        guard min(a.count, b.count) >= 3, (length - min(a.count, b.count)) * 5 <= length * 2 else { return false }
        return distance(a, b) * 5 <= length * 2
    }

    /// Letters to add, drop or swap to get from one word to the other.
    static func distance(_ a: [Character], _ b: [Character]) -> Int {
        var row = Array(0...b.count)
        for (i, x) in a.enumerated() {
            var corner = row[0]
            row[0] = i + 1
            for (j, y) in b.enumerated() {
                let next = min(row[j] + 1, row[j + 1] + 1, corner + (x == y ? 0 : 1))
                corner = row[j + 1]
                row[j + 1] = next
            }
        }
        return row[b.count]
    }
}
