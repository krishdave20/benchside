import Lexicon

/// Timers with one duration, and questions about timers that are running.
struct TimerRules: Sendable {
    let lexicon: LabLexicon

    private static let verbs: Set = ["start", "set", "run", "begin"]
    private static let timerWords: Set = ["timer", "timers", "countdown", "alarm"]
    private static let fillers: Set = [
        "timer", "timers", "countdown", "alarm", "for", "on", "of", "called", "named", "labeled", "labelled",
        "another", "new", "me", "and", "please", "with", "up", "to",
    ]

    // MARK: Starting

    func start(_ utterance: Utterance, _ elements: [Element]) -> Utterance.Result? {
        let words = utterance.words
        guard let first = words.first else { return nil }
        let saysTimer = words.contains(where: Self.timerWords.contains)
        let isVerb = Self.verbs.contains(first) && !(words.count > 1 && words[1] == "of")
        // "The ten minute timer went off" is not a request, but "ten minute timer" is.
        let isShort = saysTimer && (Self.timerWords.contains(first) || elements.first?.duration != nil)
        // "Add a timer", but not "add five minutes to the timer".
        let isAdded = first == "add" && words.count > 1 && ["a", "an", "another"].contains(words[1])
        let isAsked = isAdded || ["give", "make", "need", "want"].contains(first) || utterance.starts(with: "i need")
            || utterance.starts(with: "i want")
        let isTimeMe = utterance.starts(with: "time me") || utterance.starts(with: "time this")
        guard isVerb || isShort || isTimeMe || isAsked && saysTimer else { return nil }

        let durations = elements.compactMap(\.duration)
        guard saysTimer || isTimeMe || first != "set" && !durations.isEmpty else { return nil }
        if let duration = durations.first, duration.baseValue <= 0 { return nil }

        var issues: [ParseIssue] = saysTimer || isTimeMe ? [] : [.assumedTimer]
        let bare = elements.compactMap(\.number)
        if durations.isEmpty {
            issues.append(bare.first.map { .missingUnit($0) } ?? .missingDuration)
        }
        for (index, element) in elements.enumerated() where !element.isWord {
            let isUsed = element.duration != nil && element == elements.first { $0.duration != nil }
            let isAskedAbout = durations.isEmpty && element.number != nil && element.number == bare.first
            if !isUsed, !isAskedAbout { issues.append(.unusedNumber(elements[index].text)) }
        }
        let spoken = elements.filter(\.isWord).map { utterance.tokens[$0.tokens.lowerBound] }
        let lead = isTimeMe ? 2 : (isVerb || isAsked ? 1 : 0)
        var dropped = Self.fillers
        if isAsked { dropped.formUnion(["i", "need", "want"]) }
        let name = Utterance.name(spoken.dropFirst(lead), dropping: dropped)
        return (.startNamedTimer(name: name, duration: durations.first), issues)
    }

    // MARK: Running timers

    func timeLeft(_ utterance: Utterance) -> Utterance.Result? {
        let words = utterance.trimmed.map(\.word)
        let isQuestion = ["how long", "how much time", "how much longer", "time left", "time remaining", "what's the time left"]
            .contains(where: utterance.starts)
        let asksWhatIsLeft = words.contains { ["left", "remaining", "longer", "until", "remains"].contains($0) }
        guard isQuestion, asksWhatIsLeft else { return nil }
        guard let link = words.lastIndex(where: { ["on", "for", "in", "until"].contains($0) }) else {
            let extra = words.filter {
                !["how", "long", "much", "time", "left", "remaining", "longer", "is", "remains", "what's", "the", "there"].contains($0)
            }
            return (.timeLeft(name: nil), extra.isEmpty ? [] : [.unknownWords(extra)])
        }
        let ending: Set = ["timer", "is", "done", "finished", "finishes", "ends", "over"]
        return (.timeLeft(name: Utterance.name(utterance.trimmed[(link + 1)...], dropping: ending)), [])
    }

    func stop(_ utterance: Utterance) -> Utterance.Result? {
        let tokens = utterance.trimmed
        guard let first = tokens.first, ["stop", "cancel", "end", "kill"].contains(first.word),
            tokens.contains(where: { Self.timerWords.contains($0.word) }),
            // Two requests in one sentence. Doing only the first would be a surprise.
            !tokens.contains(where: { Self.verbs.contains($0.word) })
        else { return nil }
        return (.stopTimer(name: Utterance.name(tokens.dropFirst(), dropping: Self.fillers)), [])
    }

    /// "Pause the timer", "pause the western" and "resume the gel timer".
    func pause(_ utterance: Utterance) -> Utterance.Result? {
        let tokens = utterance.trimmed
        guard let first = tokens.first?.word, tokens.count > 1, tokens[1].word != "for",
            // Two requests in one sentence.
            !tokens.contains(where: { Self.verbs.contains($0.word) })
        else { return nil }
        let saysTimer = tokens.contains { Self.timerWords.contains($0.word) }
        let pauses = first == "pause" || saysTimer && ["hold", "freeze"].contains(first)
        guard pauses || ["resume", "unpause"].contains(first) || saysTimer && first == "continue" else { return nil }
        // These can be paused too, only not here.
        let others: Set = ["protocol", "session", "step", "music", "listening", "talking", "recording", "experiment"]
        guard saysTimer || tokens.count <= 5 && !tokens.contains(where: { others.contains($0.word) }) else { return nil }
        let name = Utterance.name(tokens.dropFirst(), dropping: Self.fillers.union(["all", "both", "it", "that", "this", "here", "again"]))
        return (pauses ? .pauseTimer(name: name) : .resumeTimer(name: name), [])
    }

    // MARK: Saved protocols

    func startProtocol(_ utterance: Utterance, _ elements: [Element]) -> Utterance.Result? {
        let tokens = utterance.trimmed
        guard let first = tokens.first, ["start", "run", "begin", "open", "load"].contains(first.word),
            // Bottles and sessions are started and opened too, and are not protocols.
            !tokens.contains(where: { ["bottle", "stock", "tube", "box", "rack", "session", "timer"].contains($0.word) }),
            tokens.count > 1, !["of", "out", "over", "up", "to"].contains(tokens[1].word),
            let name = Utterance.name(tokens.dropFirst(), dropping: ["protocol"])
        else { return nil }
        let isNamedProtocol = tokens.contains { $0.word == "protocol" }
        let isTechnique = (0..<tokens.count).contains { start in
            (start + 1...min(start + 3, tokens.count)).contains { end in
                !lexicon.terms(matching: tokens[start..<end].map(\.word).joined(separator: " "))
                    .filter { $0.category == .technique }.isEmpty
            }
        }
        let isMine = tokens[1].word == "my"
        guard isNamedProtocol || isTechnique || isMine else { return nil }
        let isSure = isNamedProtocol || isMine && isTechnique
        return (.startProtocol(name: name), isSure ? [] : [.assumedProtocol])
    }
}
