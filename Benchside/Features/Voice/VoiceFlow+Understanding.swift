/// Working out what was meant, when the rules cannot.
extension VoiceFlow {
    /// The rules go first, because they are instant and exact. Only what they cannot follow goes
    /// to the language model, and in hands-free only words that came after the app's name.
    func understand(_ text: String) async {
        activity = .preparing
        if repeatSpeakingUp(text) { return }
        if await answerAboutStep(text) || Task.isCancelled { return }
        if isContested, let rival, conversation.offerChoice(text, rival) { return }
        let isPick = if case .choosing(let readings) = conversation.phase {
            Conversation.choice(in: text, from: readings.options) != nil
        } else { false }
        var command: String?
        if let interpreter, conversation.needsRewording(text) {
            command = await answer(from: interpreter, to: text)
            guard !Task.isCancelled else { return }
        }
        _ = conversation.hear(text, reworded: command)
        // Saying which one is as good as a yes, and "the first one" can be written in many ways.
        if isPick { (isContested, wasCalled) = (false, false) }
        if isContested { conversation.doubt() }
        if wasCalled { conversation.doubtJot() }
    }

    /// "Say that again" is about the last thing he said, also if nobody had asked him.
    private func repeatSpeakingUp(_ text: String) -> Bool {
        guard !conversation.isWaiting, let last = spokeUp, last.at.timeIntervalSinceNow > -60,
            conversation.parser.parse(text).intent == .command(.repeatStep)
        else { return false }
        conversation.phase = .done(.init(last.text))
        return true
    }

    func warmUpInterpreter() {
        guard let interpreter else { return }
        Task { await interpreter.warmUp() }
    }

    /// The model's answer, or nil once `Wait.understanding` has passed.
    private func answer(from interpreter: any Interpreting, to text: String) async -> String? {
        // The model is bad at turning words into numbers, and the parser is good at it.
        let request = conversation.parser.withDigits(text)
        return await limited { await interpreter.command(for: request) }
    }

    /// What `ask` finds, or nil once `Wait.understanding` has passed.
    func limited<Answer: Sendable>(_ ask: @escaping @Sendable () async -> Answer?) async -> Answer? {
        let (answers, continuation) = AsyncStream<Answer?>.makeStream()
        let model = Task { continuation.yield(await ask()) }
        startTimer(.understanding) { _ in continuation.yield(nil) }
        defer {
            stopTimer()
            model.cancel()
        }
        for await answer in answers { return answer }
        return nil
    }
}
