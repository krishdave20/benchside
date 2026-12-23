import FoundationModels

extension Interpreting {
    /// Which of the saved sentences answers the question. Only its place in the list comes back, so nothing
    /// the model writes is ever said. Nil if none does.
    func sentence(answering question: String, among sentences: [String]) async -> Int? { nil }
}

/// The instructions for picking a sentence.
enum SentenceGuide {
    static let instructions = """
        You get a numbered list of sentences from a set of instructions, and a question.
        Answer with the number of the one sentence that answers the question.
        If no sentence answers it, answer 0. Most questions about anything else get 0.
        Answer with the number only.
        """

    static func prompt(_ question: String, _ sentences: [String]) -> String {
        sentences.enumerated().map { "\($0.offset + 1). \($0.element)" }.joined(separator: "\n") + "\n\nquestion: \(question)\nnumber:"
    }

    /// The place in the list, or nil for 0 and for anything that is not only a number.
    static func index(_ answer: String, of count: Int) -> Int? {
        let digits = answer.trimmed.hasSuffix(".") ? String(answer.trimmed.dropLast()) : answer.trimmed
        guard let number = Int(digits), (1...max(count, 1)).contains(number), count > 0 else { return nil }
        return number - 1
    }
}

@available(iOS 26.0, *)
extension OnDeviceInterpreter {
    func sentence(answering question: String, among sentences: [String]) async -> Int? {
        guard model.isAvailable else { return nil }
        let session = LanguageModelSession(model: model, instructions: SentenceGuide.instructions)
        let options = GenerationOptions(sampling: .greedy, maximumResponseTokens: 8)
        let answer = try? await session.respond(to: SentenceGuide.prompt(question, sentences), options: options).content
        return answer.flatMap { SentenceGuide.index($0, of: sentences.count) }
    }
}
