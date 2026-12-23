/// Working out what was meant, when the rules cannot.
extension VoiceFlow {
    /// The rules go first, because they are instant and exact. Only what they cannot follow goes
    /// to the language model, and in hands-free only words that came after the app's name.
    ///
    /// What is no request at all goes to the chat. Both models start at once, so nobody waits for one
    /// after the other.
    func understand(_ text: String, isFollowUp: Bool = false) async {
        activity = .preparing
        lastHeard = text
        if repeatSpeakingUp(text) { return }
        if await answerAboutStep(text) || Task.isCancelled { return }
        if isContested, let rival, conversation.offerChoice(text, rival) { return }
        let isPick = if case .choosing(let readings) = conversation.phase {
            Conversation.choice(in: text, from: readings.options) != nil
        } else { false }
        var command: String?
        var chat: Task<String?, Never>?
        if conversation.needsRewording(text) {
            if mayChat(about: text, isFollowUp: isFollowUp) { chat = startChat(text) }
            if let interpreter {
                command = await answer(from: interpreter, to: text)
                guard !Task.isCancelled else { return chat?.cancel() ?? () }
            }
        }
        _ = conversation.hear(text, reworded: command)
        if case .notice(.notUnderstood) = conversation.phase, let chat {
            await finishChat(chat, about: text, isFollowUp: isFollowUp)
        } else {
            chat?.cancel()
        }
        // Saying which one is as good as a yes, and "the first one" can be written in many ways.
        if isPick { isContested = false }
        if isContested { conversation.doubt() }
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
        Task { [interpreter, talker] in
            await interpreter?.warmUp()
            await talker?.warmUp()
        }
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
