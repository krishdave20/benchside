/// What to say aloud for each phase. Short, because the result is also on the screen.
struct SpokenText {
    var intents = IntentText()

    private var calculations: CalculationText { intents.calculations }

    func line(for conversation: Conversation) -> String? {
        if let number = conversation.unitless { return Self.whichUnit(number) }
        if let jot = conversation.jot { return Copy.text("said.\(jot.rawValue).ask") }
        return line(for: conversation.phase)
    }

    /// Every way to say it, the usual one first. Empty when there is nothing worth saying.
    func ways(for conversation: Conversation) -> [String] {
        let usual = line(for: conversation).map { [$0] } ?? []
        return switch conversation.phase {
        case .done(let reply) where reply.rest.isEmpty && !reply.ways.isEmpty: reply.ways
        case .notice(.dropped): Copy.ways("notice.dropped")
        case .notice(.notUnderstood(let heard)): Copy.ways("notice.notUnderstood", heard)
        case .askingTime(_, false) where conversation.unitless == nil: Copy.ways("said.howLong")
        case .proposed, .suggested, .thing(.confirm): conversation.isUnclear ? Copy.ways("confirm.unclear") : usual
        default: usual
        }
    }

    static func whichUnit(_ number: Double) -> String { Copy.text("said.whichUnit", number.formatted()) }

    /// Nil when there is nothing worth saying.
    func line(for phase: Conversation.Phase) -> String? {
        switch phase {
        case .idle: return nil
        case .proposed(let proposal):
            if proposal.wasUnclear { return Copy.text("confirm.unclear") }
            let inputs = calculations.spokenInputs(proposal.record, reagent: proposal.request.reagent?.canonical)
            let assumed = proposal.issues.map(intents.issue)
            return ([inputs] + assumed + [Copy.text("confirm.yesOrNo")]).joined(separator: " ")
        case .asking(let question):
            let ask = intents.ask(question)
            if question.wasUnclear, question.kind != .sayAgain { return "\(Copy.text("ask.unclear")) \(ask)" }
            let reasons = question.kind == .newValue ? [] : question.issues.filter { $0.confidence == .low }
            return (reasons.map(intents.issue) + [ask]).joined(separator: " ")
        case .answered(let answer):
            // With the numbers that were heard, so a wrong one is noticed before it is pipetted.
            let result = calculations.spokenResult(answer.record, reagent: answer.request.reagent?.canonical)
            let assumed = answer.issues.filter { $0 != .reworded && $0 != .assumedCorrection }.map(intents.issue)
            return ([result, Copy.text("said.from", calculations.spokenValues(answer.record))] + assumed).joined(separator: " ")
        case .suggested(let suggestion):
            if suggestion.wasUnclear { return Copy.text("confirm.unclear") }
            let parts = ["\(intents.understood(suggestion.intent))."] + suggestion.issues.map(intents.issue)
            return (parts + [Copy.text("confirm.yesOrNo")]).joined(separator: " ")
        case .askingTime(_, let wasUnclear): return Copy.text(wasUnclear ? "said.howLong.unclear" : "said.howLong")
        case .askingNote: return Copy.text("said.note.ask")
        case .choosing(let readings):
            let options = readings.options.enumerated().map { "\($0 + 1): \($1)." }
            return ([Copy.text(readings.wasUnclear ? "choose.unclear" : "choose.which")] + options).joined(separator: " ")
        case .thing(.ask(let question)):
            let choices = question.choices.enumerated().map { "\($0 + 1): \($1.spoken ?? $1.label)." }
            let unclear = question.wasUnclear ? [Copy.text("ask.unclear")] : []
            return (unclear + [question.text] + choices).joined(separator: " ")
        case .thing(.confirm(let proposal)):
            if proposal.wasUnclear { return Copy.text("confirm.unclear") }
            return "\(proposal.spoken) \(Copy.text("confirm.yesOrNo"))"
        case .ready, .thing(.plan), .thing(.act): return nil
        case .done(let reply): return reply.rest.isEmpty ? reply.spoken : "\(reply.spoken) \(Copy.text("said.more"))"
        case .refused(_, let error): return calculations.error(error)
        case .notAvailable(let intent): return "\(intents.understood(intent)). \(intents.notBuilt(intent))"
        case .notice(let notice): return text(notice)
        }
    }

    func text(_ notice: Conversation.Notice) -> String {
        switch notice {
        case .notUnderstood(let heard): Copy.text("notice.notUnderstood", heard)
        case .dropped: Copy.text("notice.dropped")
        case .nothingToCorrect: Copy.text("notice.nothingToCorrect")
        case .nothingToRepeat: Copy.text("notice.nothingToRepeat")
        case .sayAgain(let issues): (issues.map(intents.issue) + [Copy.text("said.again")]).joined(separator: " ")
        }
    }
}
