/// Working out what was meant, when the rules cannot.
extension VoiceFlow {
    /// The rules go first, because they are instant and exact. Only what they cannot follow goes
    /// to the language model, and in hands-free only words that came after the app's name.
    func understand(_ text: String) async {
        activity = .preparing
        var command: String?
        if let interpreter, conversation.needsRewording(text) {
            command = await answer(from: interpreter, to: text)
            guard !Task.isCancelled else { return }
        }
        _ = conversation.hear(text, reworded: command)
        if isContested { conversation.requireYes() }
    }

    func warmUpInterpreter() {
        guard let interpreter else { return }
        Task { await interpreter.warmUp() }
    }

    /// The model's answer, or nil once `Wait.understanding` has passed.
    private func answer(from interpreter: any Interpreting, to text: String) async -> String? {
        // The model is bad at turning words into numbers, and the parser is good at it.
        let request = conversation.parser.withDigits(text)
        let (answers, continuation) = AsyncStream<String?>.makeStream()
        let model = Task { continuation.yield(await interpreter.command(for: request)) }
        startTimer(.understanding) { _ in continuation.yield(nil) }
        defer {
            stopTimer()
            model.cancel()
        }
        for await answer in answers { return answer }
        return nil
    }
}
