/// Questions about the step on screen, such as "how long" and "how much of the buffer".
extension VoiceFlow {
    /// True if this was about the protocol in front and has been taken care of.
    func answerAboutStep(_ text: String) async -> Bool {
        guard !conversation.isWaiting, let item = guide?.shown else { return false }
        let parsed = conversation.parser.parse(text)
        if case .command = parsed.intent { return false }
        let said = conversation.parser.withDigits(text)
        let question = StepQuestion(said)
        let answers = StepAnswers(item)
        if case .start(let time)? = question {
            guard guide?.knows(time) == true else { return false }
            conversation.phase = .ready(.startNamedTimer(name: nil, duration: time))
            // Another guess may have heard another number.
            if isContested { conversation.doubt() }
            return true
        }
        if let reply = question.flatMap(answers.answer) {
            conversation.phase = .done(reply)
            return true
        }
        // The rest of the app may well know, as with "how much carb".
        guard conversation.needsRewording(text) || parsed.confidence == .low, StepQuestion.isQuestion(text),
            !said.contains(where: \.isNumber)
        else { return false }
        let places = answers.places
        if let interpreter, !places.isEmpty,
            let index = await limited({ await interpreter.sentence(answering: text, among: places.map(\.sentence)) }),
            places.indices.contains(index), !Task.isCancelled {
            conversation.phase = .done(answers.reply(places[index]))
            return true
        }
        guard !Task.isCancelled, question != nil else { return false }
        conversation.phase = .done(.init(Copy.text("protocol.say.missing")))
        return true
    }
}
