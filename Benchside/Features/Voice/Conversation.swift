import Lexicon

/// What to do with each thing that is said, apart from microphones and screens.
///
/// It is a struct with no timers in it. `VoiceFlow` tells it what was heard or that the time
/// to object has passed, and then shows `phase`. That keeps every rule about when the app may
/// act in one place that tests can reach.
struct Conversation {
    enum Phase: Equatable {
        case idle
        /// Read back and waiting. Nothing has been done yet.
        case proposed(Proposal)
        case asking(Question)
        case answered(Answer)
        /// The numbers cannot work, such as a target stronger than the stock.
        case refused(CalculationRequest, CalculationError)
        /// A timer or a note, with something assumed about it. Waits for a yes.
        case suggested(Suggestion)
        /// A timer without a time. Holds its name.
        case askingTime(name: String?, wasUnclear: Bool)
        /// Only "remember this" was said. Whatever comes next is the note.
        case askingNote
        /// It could have been either of two things. See `Conversation+Choosing.swift`.
        case choosing(Readings)
        /// Something the person keeps, such as a bottle. See `ThingStep`.
        case thing(ThingStep)
        /// Clear enough to do. `VoiceFlow` does it at once and calls `finish`.
        case ready(Intent)
        case done(Reply)
        /// Understood, but the feature is not built.
        case notAvailable(Intent)
        case notice(Notice)
    }

    struct Proposal: Equatable {
        let request: CalculationRequest
        let record: CalculationRecord
        let issues: [ParseIssue]
        /// False means it goes ahead once the time to say no has passed.
        var needsYes: Bool
        /// Something was said that was neither yes nor no.
        var wasUnclear = false
    }

    struct Suggestion: Equatable {
        let intent: Intent
        let issues: [ParseIssue]
        var wasUnclear = false
    }

    /// What was done, in words.
    struct Reply: Equatable {
        let text: String
        var spoken: String
        /// The parts of a long answer still to be said, for "go on". All of it is on screen.
        var rest: [String] = []
        /// What a "yes" right after this would do, such as starting the timer it offered.
        var offer: Intent?

        init(_ text: String, spoken: String? = nil, warning: String? = nil) {
            let ending = warning.map { " \($0)" } ?? ""
            self.text = text + ending
            self.spoken = (spoken ?? text) + ending
        }
    }

    struct Question: Equatable {
        enum Kind: Equatable {
            case missing(MissingInput)
            /// Too doubtful to repair with one answer.
            case sayAgain
            /// After "no".
            case newValue
        }

        let kind: Kind
        let request: CalculationRequest
        let issues: [ParseIssue]
        var wasUnclear = false
    }

    struct Answer: Equatable {
        let request: CalculationRequest
        let record: CalculationRecord
    }

    enum Notice: Equatable {
        case notUnderstood(String)
        case dropped
        case nothingToCorrect
        case nothingToRepeat
        /// Too doubtful to act on. Says why, and asks for it again.
        case sayAgain([ParseIssue])
    }

    enum Outcome: Equatable {
        case changed
        /// "Say that again." The phase is the same.
        case repeatAloud
    }

    let parser: IntentParser
    /// Changed only here and in `ThingStep.swift`.
    var phase: Phase = .idle {
        didSet {
            if !isWaiting, !isReady { isReplacing = false }
            if phase != .askingNote { jot = nil }
        }
    }
    /// The timer or note that came after the last calculation. "No, fifteen" is about that one.
    var lastDone: LastDone?
    /// What the words that are waited for in `askingNote` are for. Nil for an ordinary note.
    private(set) var jot: Jot?
    /// The unit of the last time that was said, for a bare "no, fifteen".
    private(set) var timeUnit = TimeSpan.Unit.minutes
    /// What waits for an answer takes the place of `lastDone`.
    var isReplacing = false
    /// The last calculation that was done. "Make that eighty" and "same again" refer to it.
    private(set) var last: CalculationRequest?
    /// The phase is `ready` because of a yes, so nobody has to ask again.
    private(set) var isAgreed = false

    init(parser: IntentParser) {
        self.parser = parser
    }

    // MARK: Buttons and time

    mutating func confirm() {
        if case .suggested(let suggestion) = phase { return agree(to: suggestion.intent) }
        if case .thing = phase { return confirmThing() }
        guard case .proposed(let proposal) = phase else { return }
        last = proposal.request
        lastDone = nil
        phase = .answered(Answer(request: proposal.request, record: proposal.record))
    }

    private mutating func agree(to intent: Intent) {
        isAgreed = true
        phase = .ready(intent)
    }

    /// Something that cannot be taken back, or that is doubtful, needs a yes.
    mutating func askFirst(_ command: RunCommand) {
        phase = .suggested(Suggestion(intent: .command(command), issues: []))
    }

    /// Call after doing what `.ready` asked for. Nil means it could not be done.
    mutating func finish(_ reply: Reply?) {
        guard case .ready(let intent) = phase else { return }
        isAgreed = false
        if reply == nil {
            // No step has a timer to start, so this is an ordinary timer without a time.
            if intent == .command(.stepTimer) { return phase = .askingTime(name: nil, wasUnclear: false) }
            if intent == .command(.repeatStep) { return phase = .idle }
        }
        phase = reply.map { .done($0) } ?? .notAvailable(intent)
    }

    /// The time to say no has passed. Ignored if a yes is needed, whatever the caller thinks.
    mutating func timeToObjectPassed() {
        guard case .proposed(let proposal) = phase, !proposal.needsYes else { return }
        confirm()
    }

    mutating func reject() {
        switch phase {
        // Neither of them, so it takes another try.
        case .choosing: phase = .notice(.sayAgain([]))
        case .proposed(let proposal):
            phase = .asking(Question(kind: .newValue, request: proposal.request, issues: proposal.issues))
        case .asking, .suggested, .askingTime, .askingNote, .thing: phase = .notice(.dropped)
        default: break
        }
    }

    mutating func cancel() {
        switch phase {
        case .proposed, .asking, .suggested, .askingTime, .askingNote, .choosing, .thing: phase = .notice(.dropped)
        default: phase = .idle
        }
    }

    /// Someone started to speak, the microphone failed or the app left the screen. From here
    /// only a yes counts.
    mutating func requireYes() {
        guard case .proposed(var proposal) = phase else { return }
        proposal.needsYes = true
        phase = .proposed(proposal)
    }

    /// Another guess at the same words means something else, such as another number, so nothing
    /// may start without a yes.
    mutating func doubt() {
        requireYes()
        if case .ready(let intent) = phase { phase = .suggested(Suggestion(intent: intent, issues: [])) }
    }

    /// Heard by name, so somebody else may have said it.
    mutating func doubtJot() {
        if !isAgreed, case .ready(.jot) = phase { doubt() }
    }

    // MARK: Hearing

    /// The next words are a note. They are kept as they are and never read as a request.
    var isTakingNote: Bool { phase == .askingNote }

    /// True if the rules cannot make sense of this, so it is worth asking the language model
    /// what was meant. Never while something waits for a yes or an answer: there, a wrong guess
    /// could agree to something.
    func needsRewording(_ transcript: String) -> Bool {
        guard !isWaiting, offer == nil else { return false }
        let parsed = parser.parse(transcript)
        // Only the time is missing, so asking for it is quicker.
        if case .startNamedTimer = parsed.intent, parsed.issues == [.missingDuration] { return false }
        return switch parsed.intent {
        case .command, .note, .correct, .thing: false
        case .calculate(let request): !Self.isSettledByAnswer(request, parsed.issues)
        default: parsed.confidence == .low
        }
    }

    /// `command` is the same request in plainer words, from the language model. It is used only
    /// if it says nothing the person did not say.
    mutating func hear(_ transcript: String, reworded command: String? = nil) -> Outcome {
        isAgreed = false
        if !isTakingNote, let unit = Self.timeUnit(in: transcript) { timeUnit = unit }
        let reworded = command.flatMap { parser.accept($0, insteadOf: transcript) }
        let parsed = reworded ?? parser.parse(transcript)
        if hearReply(transcript, parsed) { return .changed }
        if case .choosing(let readings) = phase, let index = Self.choice(in: transcript, from: readings.options) {
            choose(index)
            return .changed
        }
        if let offer {
            if parsed.intent == .command(.confirm), parsed.confidence == .high {
                agree(to: offer)
                return .changed
            }
            // Nobody has to take up an offer, so other talk just ends it.
            guard parsed.confidence == .high else {
                phase = .idle
                return .changed
            }
        }
        if case .command(let command) = parsed.intent {
            // "Next, spin it down" is a note, but "cancel" on its own is not.
            if !isTakingNote || [.reject, .cancel, .undo].contains(command) { return hear(command, parsed) }
        }
        if isTakingNote {
            phase = .ready(jot.map { .jot($0, transcript) } ?? .note(transcript))
            return .changed
        }
        if case .correct(let text) = parsed.intent {
            correct(with: text, parsed)
            return .changed
        }
        // A complete new request always wins. Anything less is first tried as an answer.
        let isNewRequest = parsed.confidence == .high
        if !isNewRequest {
            if case .asking(let question) = phase, answer(question, with: transcript) { return .changed }
            if setTime(transcript) { return .changed }
            if isWaitingToAct {
                markUnclear()
                return .changed
            }
            if case .proposed(var proposal) = phase {
                proposal.needsYes = true
                proposal.wasUnclear = true
                phase = .proposed(proposal)
                return .changed
            }
        }
        start(parsed)
        return .changed
    }

    private mutating func hear(_ command: RunCommand, _ parsed: ParsedIntent) -> Outcome {
        let confidence = parsed.confidence
        switch command {
        // Stopping is always safe, so "no no" counts even though it may be an echo.
        case .reject where isWaiting: reject()
        case .cancel: cancel()
        case .undo where isWaiting, .quiet where isWaiting: cancel()
        case .confirm where isWaiting:
            switch phase {
            case .proposed where confidence == .high, .suggested where confidence == .high,
                .thing(.confirm) where confidence == .high:
                confirm()
            default: markUnclear()
            }
        // With nothing to say again, "repeat" is about the step on screen.
        case .repeatStep where phase != .idle: return .repeatAloud
        case .confirm, .reject: phase = .idle
        case .gotIt where !isWaiting: phase = .idle
        case .goOn where !isWaiting: goOn()
        default:
            if isWaiting {
                markUnclear()
            } else if command == .wentWrong {
                phase = .askingNote
            } else if [.count, .lastEntry, .finishTime].contains(command) {
                phase = .notAvailable(.command(command))
            } else if confidence == .high {
                phase = .ready(.command(command))
            } else {
                // "Next next" may be an echo, and a step skipped by accident is worse than asking.
                phase = .suggested(Suggestion(intent: .command(command), issues: parsed.issues))
            }
        }
        return .changed
    }

    /// What the last reply offered to do.
    var offer: Intent? { if case .done(let reply) = phase { reply.offer } else { nil } }

    var isWaiting: Bool {
        switch phase {
        case .proposed, .asking, .suggested, .askingTime, .askingNote, .choosing, .thing: true
        default: false
        }
    }

    private var isReady: Bool { if case .ready = phase { true } else { false } }

    private var isWaitingToAct: Bool {
        switch phase {
        case .suggested, .askingTime, .askingNote, .choosing, .thing: true
        default: false
        }
    }

    private mutating func markUnclear() {
        switch phase {
        case .proposed(var proposal):
            proposal.needsYes = true
            proposal.wasUnclear = true
            phase = .proposed(proposal)
        case .asking(var question):
            question.wasUnclear = true
            phase = .asking(question)
        case .suggested(var suggestion):
            suggestion.wasUnclear = true
            phase = .suggested(suggestion)
        case .askingTime(let name, _): phase = .askingTime(name: name, wasUnclear: true)
        case .choosing(var readings):
            readings.wasUnclear = true
            phase = .choosing(readings)
        case .thing(.ask(var question)):
            question.wasUnclear = true
            phase = .thing(.ask(question))
        case .thing(.confirm(var proposal)):
            proposal.wasUnclear = true
            phase = .thing(.confirm(proposal))
        default: break
        }
    }

    private mutating func start(_ parsed: ParsedIntent) {
        isReplacing = false
        switch parsed.intent {
        case .calculate(let request): propose(request, parsed.issues)
        case .repeatCalculation(let volume):
            guard let last else { return phase = .notice(.nothingToRepeat) }
            guard let request = parser.repeating(last, for: volume) else {
                return phase = .asking(Question(kind: .sayAgain, request: last, issues: parsed.issues))
            }
            propose(request, parsed.issues)
        case .unrecognized(let text):
            if case .asking = phase { markUnclear() } else { phase = .notice(.notUnderstood(text)) }
        case .startTimer, .startNamedTimer, .note, .timeLeft, .stopTimer, .pauseTimer, .resumeTimer, .remind: suggest(parsed)
        case .jot(let kind, let text):
            guard text.isEmpty else { return phase = .ready(parsed.intent) }
            ask(for: kind)
        case .readQuestions, .lookUp: phase = .ready(parsed.intent)
        // Always read back before anything changes, so nothing has to be asked first.
        case .thing(let request): phase = .thing(.plan(request))
        case .startProtocol(let name):
            phase = .thing(.plan(ThingRequest(action: .start, kind: .savedProtocol, name: name)))
        default: phase = .notAvailable(parsed.intent)
        }
    }

    // MARK: Timers and notes

    mutating func ask(for kind: Jot) {
        phase = .askingNote
        jot = kind
    }

    /// These can be undone, so what was heard clearly needs no yes. Doubt still does.
    private mutating func suggest(_ parsed: ParsedIntent) {
        if parsed.intent == .note("") { return phase = .askingNote }
        // Asking for the time changes nothing, so the model's wording is good enough.
        if case .timeLeft = parsed.intent, parsed.issues == [.reworded] { return phase = .ready(parsed.intent) }
        if case .startNamedTimer(let name, nil) = parsed.intent, parsed.issues == [.missingDuration] {
            return phase = .askingTime(name: name, wasUnclear: false)
        }
        if case .remind(let reminder) = parsed.intent {
            // "In 2 days at 9 am to split cells" left half a time in the words.
            let isPartial = ["at", "on", "in"].contains(reminder.text.split(separator: " ").first.map { $0.lowercased() })
            if parsed.issues == [.missingTime], !isPartial { return phase = .askingTime(name: reminder.text, wasUnclear: false) }
            // A yes would not say whether nine is in the morning.
            if parsed.issues.contains(.ambiguousTime) { return phase = .notice(.sayAgain([.ambiguousTime])) }
        }
        phase = switch parsed.confidence {
        case .high: .ready(parsed.intent)
        case .medium: .suggested(Suggestion(intent: parsed.intent, issues: parsed.issues))
        case .low: .notice(.sayAgain(parsed.issues.filter { $0.confidence == .low }))
        }
    }

    /// "Ten minutes", as the answer to "how long?" or in place of the time that was read back.
    /// False if `transcript` is not a time.
    private mutating func setTime(_ transcript: String) -> Bool {
        let timer: String?
        switch phase {
        case .askingTime(let name, _): timer = name
        case .suggested(let suggestion):
            guard case .startNamedTimer(let name, _) = suggestion.intent else { return false }
            timer = name
        default: return false
        }
        if let time = time(in: transcript) {
            phase = .ready(.startNamedTimer(name: timer, duration: time))
            return true
        }
        // "No, fifteen", about a time that was read back.
        guard case .suggested(let suggestion) = phase, case .startNamedTimer(_, .some) = suggestion.intent,
            let time = bareTime(in: transcript)
        else { return false }
        phase = .suggested(Suggestion(intent: .startNamedTimer(name: timer, duration: time), issues: [.assumedCorrection]))
        return true
    }

    // MARK: Building a request

    /// `wasAnswered` means a reply to a question filled a gap. If the first sentence put a number
    /// in the wrong place, the reply completes a wrong sum, so silence must not count as a yes.
    private mutating func propose(
        _ request: CalculationRequest, _ issues: [ParseIssue], wasAnswered: Bool = false
    ) {
        // A master mix needs a list, which cannot be given as one spoken answer.
        if request.missing.contains(.field(.components)) {
            return phase = .notAvailable(.calculate(request))
        }
        guard Self.isSettledByAnswer(request, issues) else {
            return phase = .asking(Question(kind: .sayAgain, request: request, issues: issues))
        }
        if let missing = request.missing.first {
            return phase = .asking(Question(kind: .missing(missing), request: request, issues: issues))
        }
        guard let inputs = request.inputs else {
            return phase = .asking(Question(kind: .sayAgain, request: request, issues: issues))
        }
        do {
            // Working it out has no side effects, so it is done before asking. Impossible
            // numbers are then refused without a pointless "yes or no".
            let record = try inputs.run()
            let needsYes = wasAnswered || issues.contains { $0.confidence < .high }
            phase = .proposed(Proposal(request: request, record: record, issues: issues, needsYes: needsYes))
        } catch let error as CalculationError {
            phase = .refused(request, error)
        } catch {
            phase = .asking(Question(kind: .sayAgain, request: request, issues: issues))
        }
    }

    /// A calculation that a step asks for. Its numbers were read and not said, so it always needs a yes.
    mutating func workOut(_ request: CalculationRequest) {
        isAgreed = false
        propose(request, [], wasAnswered: true)
    }

    /// Whether one more answer is enough, or the whole request has to be said again.
    private static func isSettledByAnswer(_ request: CalculationRequest, _ issues: [ParseIssue]) -> Bool {
        issues.allSatisfy { issue in
            switch issue {
            case .ambiguousUnit, .missingUnit: !request.missing.isEmpty
            default: issue.confidence != .low
            }
        }
    }

    /// False if `transcript` does not answer the question.
    private mutating func answer(_ question: Question, with transcript: String) -> Bool {
        switch question.kind {
        case .sayAgain: return false
        case .newValue:
            guard let request = parser.correct(question.request, with: transcript) else { return false }
            propose(request, question.issues)
        case .missing:
            guard let request = parser.answer(transcript, to: question.request) else { return false }
            let added = request.known.filter { !question.request.known.contains($0) }
            propose(request, added.reduce(question.issues) { $0.settled(by: $1.value) }, wasAnswered: true)
        }
        return true
    }

    private mutating func correct(with text: String, _ parsed: ParsedIntent) {
        // Never the last calculation while a timer is being asked about.
        if isWaitingToAct {
            if !setTime(text) { markUnclear() }
            return
        }
        let target: (request: CalculationRequest, issues: [ParseIssue])?
        switch phase {
        case .proposed(let proposal): target = (proposal.request, proposal.issues)
        case .asking(let question):
            // "No, ten mils" can be the answer to a question about a missing volume.
            if answer(question, with: text) { return }
            target = (question.request, question.issues)
        case .refused(let request, _): target = (request, [])
        default:
            if replaceLastDone(with: text) { return }
            target = last.map { ($0, []) }
        }
        guard let target else { return phase = .notice(.nothingToCorrect) }
        guard let request = parser.correct(target.request, with: text) else {
            phase = .asking(
                Question(kind: .sayAgain, request: target.request, issues: target.issues, wasUnclear: true))
            return
        }
        propose(request, target.issues + parsed.issues.filter { !target.issues.contains($0) })
    }
}
