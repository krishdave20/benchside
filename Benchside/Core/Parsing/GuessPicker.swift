/// Chooses between several guesses at the same sound.
///
/// A recognizer ranks its guesses by how likely the words are in everyday English, where
/// "how much gone" and "how much kan" are both odd. The parser knows which one makes sense.
extension IntentParser {
    struct Pick: Equatable {
        let text: String
        /// Another guess makes just as much sense and means something else, such as a different
        /// number. Then only a yes may go ahead.
        let isContested: Bool
        /// The next likeliest thing that was meant, if there is one. The two are offered to choose from.
        var rival: String?
    }

    /// `guesses` come best first. The first one wins unless a later one is clearly better
    /// understood. Nil if there are none.
    func pick(from guesses: [String]) -> Pick? {
        guard let first = guesses.first else { return nil }
        let read = guesses.map { (text: $0, parsed: parse($0)) }
        // Yes, no and corrections are short, so another guess can easily turn one into the
        // other. The recognizer's own order stands for those.
        if case .command = read[0].parsed.intent { return Pick(text: first, isContested: false) }
        let ranks = read.map { rank($0.parsed) }
        guard let best = ranks.max(), let index = ranks.firstIndex(of: best) else { return nil }
        guard best > 0 else {
            // A bare "fifteen" answers a question but is not a request, so it is judged by its
            // numbers. If another guess says "fifty", that has to be asked about.
            return Pick(text: first, isContested: guesses.contains { numbers(in: $0) != numbers(in: first) })
        }
        let isContested = read.indices.contains { ranks[$0] == best && !isSame(read[$0].parsed.intent, read[index].parsed.intent) }
        return Pick(text: read[index].text, isContested: isContested)
    }

    /// The same for two recognizers that listened to the same sound. Each list comes best first.
    ///
    /// They make different mistakes, so what both of them understood is very likely right. Anything
    /// only one of them understood has to be asked about, however sure that one is.
    ///
    /// `names` are the person's own, such as a bottle or a protocol. `canRepair` is false while a
    /// question is waiting: there, "no" has to stay "no".
    func pick(fromEach hearings: [[String]], names: [String] = [], canRepair: Bool = false) -> Pick? {
        let heard = hearings.filter { !$0.isEmpty }
        guard var pick = agreed(heard, names: names, canRepair: canRepair) else { return nil }
        if pick.isContested, canRepair { pick.rival = rival(of: pick.text, in: heard, names) }
        return pick
    }

    /// What one of the recognizers makes of it alone, if that means something else. Its best guess
    /// counts for more than an unlikely one that happens to make sense.
    private func rival(of text: String, in heard: [[String]], _ names: [String]) -> String? {
        let own = Set(names.flatMap { plain($0) })
        let meaning = meaning(of: text)
        let texts = heard.compactMap { list in pick(from: list).map { likelier(than: $0, in: list, own).text } } + heard.map { $0[0] }
        let found = texts.flatMap { [$0] + variants(of: $0, names) }
            .map { (text: $0, parsed: parse($0)) }
            .filter { rank($0.parsed) > 0 && !soundsOff($0.parsed.intent, own) && self.meaning(of: $0.text) != meaning }
        if let best = found.map({ rank($0.parsed) }).max() { return found.first { rank($0.parsed) == best }?.text }
        // Something further down a list that makes just as much sense, such as another number.
        let rank = rank(parse(text))
        let other = heard.joined().first {
            let parsed = parse($0)
            return self.rank(parsed) == rank && rank > 0 && !isSame(parsed.intent, parse(text).intent)
        }
        return other ?? (rank > 0 ? otherNumber(text) : nil)
    }

    private func agreed(_ heard: [[String]], names: [String], canRepair: Bool) -> Pick? {
        // Turn by turn, so that neither one's unlikely guesses come before the other's best.
        let guesses = (0..<(heard.map(\.count).max() ?? 0)).flatMap { index in
            heard.compactMap { index < $0.count ? $0[index] : nil }
        }
        guard let first = pick(from: guesses) else { return nil }
        let own = Set(names.flatMap { plain($0) })
        let pick = likelier(than: first, in: guesses, own)
        let firsts = heard.map { $0[0] }
        if canRepair, let better = repaired(pick, firsts, own, names) ?? command(pick, firsts) {
            return Pick(text: better, isContested: true)
        }
        guard !pick.isContested, !soundsOff(parse(pick.text).intent, own) else { return Pick(text: pick.text, isContested: true) }
        guard heard.count > 1 else { return pick }
        let meaning = meaning(of: pick.text)
        let isBacked = heard.allSatisfy { list in
            // A note can say anything, so only the likeliest words of each count.
            if case .words = meaning { return self.meaning(of: list[0]) == meaning }
            guard let one = self.pick(from: list) else { return false }
            return self.meaning(of: likelier(than: one, in: list, own).text) == meaning
        }
        return Pick(text: pick.text, isContested: !isBacked)
    }

    /// Among guesses that make equal sense, the one with the fewest words nobody uses at the bench:
    /// a timer for the gel rather than for the gym.
    private func likelier(than pick: Pick, in guesses: [String], _ own: Set<Substring>) -> Pick {
        guard let words = freeWords(parse(pick.text).intent) else { return pick }
        var best = (text: pick.text, unknown: unknown(words, own))
        let rank = rank(parse(pick.text))
        for guess in guesses where best.unknown > 0 {
            let parsed = parse(guess)
            guard self.rank(parsed) == rank, let words = freeWords(parsed.intent) else { continue }
            let count = unknown(words, own)
            if count < best.unknown { best = (guess, count) }
        }
        return Pick(text: best.text, isContested: pick.isContested)
    }

    /// The best repair of what either of them likely heard, if that makes more sense.
    private func repaired(_ pick: Pick, _ firsts: [String], _ own: Set<Substring>, _ names: [String]) -> String? {
        let parsed = parse(pick.text)
        if case .command = parsed.intent { return nil }
        let isFree = freeWords(parsed.intent) != nil
        let least = soundsOff(parsed.intent, own) ? 0 : rank(parsed)
        let repairs = ([pick.text] + firsts).flatMap { variants(of: $0, names) }.map { (text: $0, parsed: parse($0)) }
            .filter { !soundsOff($0.parsed.intent, own) }
        guard let best = repairs.max(by: { rank($0.parsed) < rank($1.parsed) }) else { return nil }
        let better = rank(best.parsed)
        if better > least || isFree && better == least { return best.text }
        // It made sense before, but it named nothing there is.
        var texts = [pick.text]
        if least == 0 { texts += firsts }
        if case .calculate(let request) = parsed.intent, request.reagent == nil { texts += firsts }
        return texts.flatMap { soundRepairs($0, names: names) }.first { rank(parse($0)) >= max(least, 1) }
    }

    /// What a guess may have been, by habit and by sound.
    private func variants(of text: String, _ names: [String]) -> [String] {
        let repaired = GuessRepairs.repaired(text)
        return [repaired].compactMap(\.self) + soundRepairs(repaired ?? text, names: names)
    }

    /// "Read me the staff" from one and "read me the step" from the other. Never a yes or a no.
    private func command(_ pick: Pick, _ firsts: [String]) -> String? {
        guard case .unrecognized = parse(pick.text).intent, numbers(in: pick.text).isEmpty else { return nil }
        return firsts.first {
            if case .command(let command) = parse($0).intent { ![.confirm, .reject, .cancel, .undo].contains(command) } else { false }
        }
    }

    /// Both recognizers can make the same mistake, and these are the places where it shows.
    private func soundsOff(_ intent: Intent, _ own: Set<Substring>) -> Bool {
        switch intent {
        // "How much hundred x cliff": the strength was heard, and what it is of was not.
        case .calculate(let request):
            guard request.reagent == nil, case .foldConcentration? = request[.stockConcentration] else { return false }
            return true
        // "The heat shop."
        case .startNamedTimer(let name?, _): return unknown(name, own) > 0
        default: return false
        }
    }

    /// Words that can be anything, so the parser can't tell whether they make sense.
    private func freeWords(_ intent: Intent) -> String? {
        switch intent {
        case .note(let words): words
        case .startNamedTimer(let name?, _): name
        case .remind(let reminder): reminder.text
        default: nil
        }
    }

    private func unknown(_ text: String, _ own: Set<Substring>) -> Int {
        plain(text).count { !lexicon.knows(word: String($0)) && !own.contains($0) && !$0.allSatisfy(\.isNumber) }
    }

    private enum Meaning: Equatable {
        case request(Intent)
        /// Word for word, for notes and for what is no request by itself.
        case words([Substring])
    }

    private func meaning(of text: String) -> Meaning {
        let intent = parse(text).intent
        switch intent {
        case .note(let words), .jot(_, let words): return .words(plain(words))
        case .unrecognized: return .words(plain(text))
        default: return .request(intent)
        }
    }

    /// Without capitals and punctuation, and with numbers as digits.
    private func plain(_ text: String) -> [Substring] {
        withDigits(text).lowercased().split { !$0.isLetter && !$0.isNumber && $0 != "." && $0 != "'" }
            .map { $0.last == "." ? $0.dropLast() : $0 }.filter { !$0.isEmpty }
    }

    /// Two wordings of a note, or two spellings of a timer's name, are not worth a question.
    private func isSame(_ a: Intent, _ b: Intent) -> Bool {
        switch (a, b) {
        case (.note, .note), (.timeLeft, .timeLeft): true
        case (.startNamedTimer(_, let first), .startNamedTimer(_, let second)): first == second
        default: a == b
        }
    }

    private func numbers(in text: String) -> [String] {
        withDigits(text).split { !$0.isNumber && $0 != "." }.map { $0.trimmingPrefix(".") }.map(String.init)
            .filter { !$0.isEmpty }
    }

    /// How well a guess was understood: 0 not at all, up to 5 for a complete request.
    private func rank(_ parsed: ParsedIntent) -> Int {
        switch parsed.intent {
        case .unrecognized, .command: 0
        case .calculate(let request):
            if request.inputs == nil {
                // Something is still to come either way. A leftover number is worse than that.
                parsed.issues.contains { $0.confidence == .low } ? 1 : 2
            } else {
                parsed.confidence == .high ? 5 : parsed.confidence == .medium ? 4 : 3
            }
        default: parsed.confidence == .high ? 5 : parsed.confidence == .medium ? 3 : 1
        }
    }
}
