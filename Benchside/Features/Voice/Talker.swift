import FoundationModels

/// Talks about what is going on, in a chat that remembers what was said a moment ago.
///
/// It only finds words. It can't start, save or change anything, and `TalkCheck` goes through what it
/// says. Everything that does something goes through the rules.
protocol Talking: Sendable {
    func warmUp() async
    /// Nil if there is no model, or if it has nothing to say.
    func answer(_ said: String, scene: [String], earlier: [TalkGuide.Turn], isFunny: Bool) async -> String?
}

/// Apple's language model on the phone. Nothing is sent anywhere, and the chat is only in memory.
@available(iOS 26.0, *)
actor OnDeviceTalker: Talking {
    private let model = SystemLanguageModel(guardrails: .permissiveContentTransformations)

    /// Nil on phones without Apple Intelligence, or with it turned off.
    static func ifAvailable() -> OnDeviceTalker? { SystemLanguageModel.default.isAvailable ? OnDeviceTalker() : nil }

    func warmUp() {
        guard model.isAvailable else { return }
        LanguageModelSession(model: model).prewarm()
    }

    func answer(_ said: String, scene: [String], earlier: [TalkGuide.Turn], isFunny: Bool) async -> String? {
        // A new session each time, so the model always sees the bench as it is now and not as it was.
        let turns = TalkGuide.examples(isFunny: isFunny) + earlier
        let entries: [Transcript.Entry] = [
            .instructions(.init(segments: Self.text(TalkGuide.instructions(scene: scene, isFunny: isFunny)), toolDefinitions: [])),
        ] + turns.flatMap {
            [.prompt(.init(segments: Self.text($0.said))), .response(.init(assetIDs: [], segments: Self.text($0.answer)))]
        }
        let session = LanguageModelSession(model: model, transcript: FoundationModels.Transcript(entries: entries))
        let options = GenerationOptions(samplingMode: .random(probabilityThreshold: 0.9), temperature: 0.6, maximumResponseTokens: 90)
        return try? await session.respond(to: said, options: options).content
    }

    private typealias Transcript = FoundationModels.Transcript
    private static func text(_ words: String) -> [Transcript.Segment] { [.text(.init(content: words))] }
}
