import Foundation

/// Talking about what is going on, when nothing was asked that the app can do.
extension VoiceFlow {
    /// After this long the chat starts from nothing.
    private static let chatLasts: TimeInterval = 15 * 60
    private static let mostTurnsKept = 6

    /// Right after an answer, people also talk to each other. Then only the next thing in a chat, or
    /// something that sounds like a question, is taken as said to him.
    func mayChat(about text: String, isFollowUp: Bool) -> Bool {
        guard talker != nil || TalkCheck.isAboutSafety(text) else { return false }
        guard isFollowUp else { return true }
        if case .done(let reply) = conversation.phase, reply.isChat { return true }
        let openings = ["why", "what", "how", "when", "where", "who", "which", "is", "are", "can", "could", "should", "do", "does", "did", "will", "would", "tell"]
        let first = text.lowercased().split { !$0.isLetter }.first { !["and", "so", "but", "okay", "ok", "well", "wait"].contains($0) }
        return first.map { openings.contains(String($0)) } ?? false
    }

    /// The answer, before anything checked it. Nil if there is none.
    func startChat(_ text: String) -> Task<String?, Never> {
        forgetOldChat()
        // Never a guess from a model.
        if TalkCheck.isAboutSafety(text) { return Task { nil } }
        let (scene, earlier, isFunny) = (scene?(text) ?? [], earlier, Jokes.shared.isOn)
        return Task { [talker] in await talker?.answer(text, scene: scene, earlier: earlier, isFunny: isFunny) }
    }

    /// Leaves "not understood" as it is if the words were for somebody else.
    func finishChat(_ chat: Task<String?, Never>, about text: String, isFollowUp: Bool = false) async {
        if TalkCheck.isAboutSafety(text) { return say(Copy.text("talk.safety")) }
        if TalkCheck.isAboutLimits(text) {
            chat.cancel()
            return say(Copy.text("talk.limits"))
        }
        if text.lowercased().contains(#/^\W*(?:are )?you sure\W*$/#) {
            chat.cancel()
            return say(Copy.text("talk.sure"))
        }
        if text.lowercased().contains(#/\bwhat did (?:i|you) (?:just )?say\b/#) {
            chat.cancel()
            guard let last = earlier.last else { return say(Copy.text("talk.nothingYet")) }
            let isHis = text.lowercased().contains("did you")
            return say(Copy.text(isHis ? "talk.erlenSaid" : "talk.youSaid", isHis ? last.answer : last.said))
        }
        let (answers, continuation) = AsyncStream<String?>.makeStream()
        let waiting = Task { continuation.yield(await chat.value) }
        startTimer(.talking) { _ in continuation.yield(nil) }
        defer {
            stopTimer()
            waiting.cancel()
        }
        for await answer in answers {
            guard !Task.isCancelled else { return chat.cancel() }
            guard let answer else {
                chat.cancel()
                return say(Copy.text("talk.notSure"))
            }
            // Nobody else was meant if they tapped the microphone or typed it.
            if TalkCheck.isNone(answer) { return isFollowUp || isHandsFree ? () : say(Copy.text("talk.notSure")) }
            let check = TalkCheck(withDigits: conversation.parser.withDigits)
            let known = (scene?(text) ?? []) + earlier.flatMap { [$0.said, $0.answer] } + [text]
            if let passed = check.passed(answer, known: known) { return say(passed) }
            let isNumber = !check.numbers(in: answer).isEmpty
            return say(Copy.text(isNumber ? "talk.noNumber" : "talk.notSure"))
        }
    }

    private func say(_ words: String) {
        var reply = Conversation.Reply(words)
        reply.isChat = true
        conversation.phase = .done(reply)
    }

    /// What was asked for and what came of it, also when it was a timer or a sum, so "why?" and "what
    /// did I just say?" have something to go on.
    func rememberExchange(_ line: String?) {
        guard let said = lastHeard, let line, !conversation.isUnclear else { return }
        lastHeard = nil
        if case .notice(.notUnderstood) = conversation.phase { return }
        forgetOldChat()
        earlier.append(.init(said: said, answer: line))
        earlier.removeFirst(max(0, earlier.count - Self.mostTurnsKept))
        earlierEnded = .now
    }

    private func forgetOldChat() {
        if let earlierEnded, earlierEnded.timeIntervalSinceNow < -Self.chatLasts { earlier = [] }
    }
}
