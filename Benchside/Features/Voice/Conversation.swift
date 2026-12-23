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
    }

    enum Outcome: Equatable {
        case changed
        /// "Say that again." The phase is the same.
        case repeatAloud
    }

    let parser: IntentParser
    private(set) var phase: Phase = .idle
    /// The last calculation that was done. "Make that eighty" and "same again" refer to it.
    private(set) var last: CalculationRequest?

    init(parser: IntentParser) {
        self.parser = parser
    }

    // MARK: Buttons and time

    mutating func confirm() {
        guard case .proposed(let proposal) = phase else { return }
        last = proposal.request
        phase = .answered(Answer(request: proposal.request, record: proposal.record))
    }

    /// The time to say no has passed. Ignored if a yes is needed, whatever the caller thinks.
    mutating func timeToObjectPassed() {
        guard case .proposed(let proposal) = phase, !proposal.needsYes else { return }
        confirm()
    }

    mutating func reject() {
        switch phase {
        case .proposed(let proposal):
            phase = .asking(Question(kind: .newValue, request: proposal.request, issues: proposal.issues))
        case .asking: phase = .notice(.dropped)
        default: break
        }
    }

    mutating func cancel() {
        switch phase {
        case .proposed, .asking: phase = .notice(.dropped)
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

    // MARK: Hearing

    /// True if the rules cannot make sense of this, so it is worth asking the language model
    /// what was meant. Never while something waits for a yes or an answer: there, a wrong guess
    /// could agree to something.
    func needsRewording(_ transcript: String) -> Bool {
        guard !isWaiting else { return false }
        let parsed = parser.parse(transcript)
        return switch parsed.intent {
        case .command, .note, .correct: false
        case .calculate(let request): !Self.isSettledByAnswer(request, parsed.issues)
        default: parsed.confidence == .low
        }
    }

    /// `command` is the same request in plainer words, from the language model. It is used only
    /// if it says nothing the person did not say.
    mutating func hear(_ transcript: String, reworded command: String? = nil) -> Outcome {
        let reworded = command.flatMap { parser.accept($0, insteadOf: transcript) }
        let parsed = reworded ?? parser.parse(transcript)
        if case .command(let command) = parsed.intent {
            return hear(command, parsed.confidence)
        }
        if case .correct(let text) = parsed.intent {
            correct(with: text, parsed)
            return .changed
        }
        // A complete new request always wins. Anything less is first tried as an answer.
        let isNewRequest = parsed.confidence == .high
        if !isNewRequest {
            if case .asking(let question) = phase, answer(question, with: transcript) { return .changed }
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

    private mutating func hear(_ command: RunCommand, _ confidence: Confidence) -> Outcome {
        switch command {
        // Stopping is always safe, so "no no" counts even though it may be an echo.
        case .reject where isWaiting: reject()
        case .cancel: cancel()
        case .undo where isWaiting: cancel()
        case .confirm where isWaiting:
            if case .proposed = phase, confidence == .high { confirm() } else { markUnclear() }
        case .repeatStep: return .repeatAloud
        case .confirm, .reject: phase = .idle
        default:
            if isWaiting { markUnclear() } else { phase = .notAvailable(.command(command)) }
        }
        return .changed
    }

    private var isWaiting: Bool {
        switch phase {
        case .proposed, .asking: true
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
        default: break
        }
    }

    private mutating func start(_ parsed: ParsedIntent) {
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
        default: phase = .notAvailable(parsed.intent)
        }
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
        let target: (request: CalculationRequest, issues: [ParseIssue])?
        switch phase {
        case .proposed(let proposal): target = (proposal.request, proposal.issues)
        case .asking(let question):
            // "No, ten mils" can be the answer to a question about a missing volume.
            if answer(question, with: text) { return }
            target = (question.request, question.issues)
        case .refused(let request, _): target = (request, [])
        default: target = last.map { ($0, []) }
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
