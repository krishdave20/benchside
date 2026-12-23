import FoundationModels

/// Puts a request someone made in their own words as one plain command the parser knows.
///
/// It only rewords. The parser reads the result, `IntentParser.accept` checks every number in
/// it, and the calculators do the sums.
protocol Interpreting: Sendable {
    /// Loads the model early, so the first answer does not have to wait for it.
    func warmUp() async
    /// Nil if the model is not there, is too slow or does not see a request.
    func command(for transcript: String) async -> String?
    /// See `Interpreter+Steps.swift`.
    func sentence(answering question: String, among sentences: [String]) async -> Int?
}

/// Apple's language model on the phone. Nothing is sent anywhere, and nothing is kept: each
/// request gets a new session that is thrown away after one answer.
@available(iOS 26.0, *)
actor OnDeviceInterpreter: Interpreting {
    // The model only rewords what was said. This setting is Apple's for that, and it stops
    // words such as "kill the timer" from being refused.
    let model = SystemLanguageModel(guardrails: .permissiveContentTransformations)
    private var next: LanguageModelSession?

    /// Nil on phones without Apple Intelligence, or with it turned off.
    static func ifAvailable() -> OnDeviceInterpreter? {
        SystemLanguageModel.default.isAvailable ? OnDeviceInterpreter() : nil
    }

    func warmUp() {
        guard model.isAvailable, next == nil else { return }
        let session = LanguageModelSession(model: model, instructions: InterpreterGuide.instructions)
        session.prewarm()
        next = session
    }

    func command(for transcript: String) async -> String? {
        warmUp()
        guard let session = next else { return nil }
        next = nil
        // `.greedy` always takes the likeliest word, so the same request gets the same answer.
        let options = GenerationOptions(samplingMode: .greedy, maximumResponseTokens: 80)
        let answer = try? await session.respond(to: InterpreterGuide.prompt(transcript), options: options).content
        return answer.flatMap(InterpreterGuide.command)
    }
}
