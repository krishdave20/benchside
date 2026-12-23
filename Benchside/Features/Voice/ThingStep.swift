/// Where a request about something saved stands. The feature that owns it does the checking, so
/// every step begins with its plan and nothing changes before the yes.
enum ThingStep: Equatable {
    /// `VoiceFlow` asks the feature what would happen.
    case plan(ThingRequest)
    case ask(Question)
    /// Read back, and waiting for a yes. Only for deleting, and for what may have been misheard.
    case confirm(Proposal)
    /// `VoiceFlow` has the feature do it.
    case act(ThingRequest)

    struct Question: Equatable {
        let request: ThingRequest
        let field: ThingRequest.Field
        let text: String
        /// What it could be, when several things match.
        var choices: [ThingRequest.Choice] = []
        var wasUnclear = false
    }

    struct Proposal: Equatable {
        let request: ThingRequest
        let readBack: String
        let spoken: String
        var wasUnclear = false
    }
}

extension Conversation {
    /// What the feature said about the request.
    mutating func take(_ plan: ThingPlan?, for request: ThingRequest) {
        guard case .thing(.plan(request)) = phase else { return }
        switch plan {
        case .ready(let readBack, let spoken, let needsYes):
            // Everything else says what it did, and can be taken back.
            let isDeleting = request.action == .remove && request.kind != .lowItem
            phase = needsYes && (isDeleting || isThingDoubtful)
                ? .thing(.confirm(.init(request: request, readBack: readBack, spoken: spoken ?? readBack)))
                : .thing(.act(request))
        case .missing(let field, let question):
            // "Ten percent" was heard. Only the kind of percent is missing.
            let isPercent = if field == .concentration, case .percent? = request.details[field] { true } else { false }
            let text = isPercent ? Copy.text("ask.percentType") : question
            phase = .thing(.ask(.init(request: request, field: field, text: text)))
        case .which(let field, let choices):
            phase = .thing(.ask(.init(request: request, field: field, text: Copy.text("kept.which"), choices: choices)))
        case .refused(let reason): phase = .done(Reply(reason))
        case nil: phase = .done(Reply(request.name.map { Copy.text("kept.unknown", $0) } ?? Copy.text("kept.nothing")))
        }
    }

    /// What came of it, or why it could not be done after all.
    ///
    /// "No, make that fifteen" can still change it if it can be taken back. A reminder has no kind and
    /// keeps its time elsewhere, so that one is said again.
    mutating func finishThing(_ reply: Reply, canUndo: Bool = false) {
        guard case .thing(.act(let request)) = phase else { return }
        phase = .done(reply)
        if request.kind != nil || request.action != .make { lastReminder = nil }
        remember(.thing(request), canReplace: canUndo && request.kind != nil && request.action != .remove)
    }

    /// One of the buttons under "which one?".
    mutating func pick(_ choice: ThingRequest.Choice) {
        guard case .thing(.ask(let question)) = phase, question.choices.contains(choice) else { return }
        var request = question.request
        request.picked[question.field] = choice.id
        phase = .thing(.plan(request))
    }

    mutating func confirmThing() {
        guard case .thing(.confirm(let proposal)) = phase else { return }
        phase = .thing(.act(proposal.request))
    }

    /// True if the words were a reply to the question or the read-back. A complete new request is
    /// not, and neither are "yes", "no" and "cancel", which every read-back handles the same way.
    mutating func hearReply(_ transcript: String, _ parsed: ParsedIntent) -> Bool {
        guard case .thing(let step) = phase else { return false }
        switch step {
        case .plan, .act: return false
        case .ask(var question):
            if case .command(let command) = parsed.intent, command != .skip || question.field != .location { return false }
            if let request = parser.things.answer(transcript, to: question.field, choices: question.choices, in: question.request) {
                phase = .thing(.plan(request))
                return true
            }
            guard parsed.confidence != .high else { return false }
            question.wasUnclear = true
            phase = .thing(.ask(question))
        case .confirm(var proposal):
            if case .command = parsed.intent { return false }
            let words = if case .correct(let text) = parsed.intent { text } else { transcript }
            if let request = parser.things.correct(proposal.request, with: words) {
                phase = .thing(.plan(request))
                return true
            }
            if case .correct = parsed.intent {} else if parsed.confidence == .high { return false }
            proposal.wasUnclear = true
            phase = .thing(.confirm(proposal))
        }
        return true
    }
}
