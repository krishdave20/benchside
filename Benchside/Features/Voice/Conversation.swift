import Lexicon

/// What to do with each thing that is said, apart from microphones and screens.
///
/// It is a struct with no timers in it. `VoiceFlow` tells it what was heard or that the time
/// to object has passed, and then shows `phase`. That keeps every rule about when the app may
/// act in one place that tests can reach.
struct Conversation {
    enum Phase: Equatable {
        case idle
        /// The numbers could have been others, so they are read back. Waits for a yes.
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
        /// Other ways to say `spoken`, so that he does not sound like a recording. The facts are the same.
        var ways: [String] = []
        /// Worded by the language model, so the screen says so.
        var isChat = false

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
        /// What was assumed. It is said together with the result.
        var issues: [ParseIssue] = []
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
            if case .askingTime = phase {} else { unitless = nil }
        }
    }
    /// The timer or note that came after the last calculation. "No, fifteen" is about that one.
    var lastDone: LastDone?
    /// What the words that are waited for in `askingNote` are for. Nil for an ordinary note.
    private(set) var jot: Jot?
    /// The unit of the last time that was said, for a bare "no, fifteen".
    private(set) var timeUnit = TimeSpan.Unit.minutes
    /// The last reminder with a time of day, for "no, six".
    var lastReminder: Reminder?
    /// The last question to the science book, for "and EDTA?".
    var lastLookUp: LookUp?
    /// What was answered last in a calculation. A bare "nope, twenty" is about that.
    private var lastField: Field?
    /// The number in "set a timer for five", which could be minutes or seconds.
    private(set) var unitless: Double?
    /// What waits for an answer takes the place of `lastDone`.
    var isReplacing = false
    /// The last calculation that was done. "Make that eighty" and "same again" refer to it.
    private(set) var last: CalculationRequest?
    /// The phase is `ready` because of a yes, so nobody has to ask again.
    private(set) var isAgreed = false
    /// The request about something saved may have been misheard, so it is read back first.
    private(set) var isThingDoubtful = false

    init(parser: IntentParser) {
        self.parser = parser
    }

    // MARK: Buttons and time

    mutating func confirm() {
        if case .suggested(let suggestion) = phase { return agree(to: suggestion.intent) }
        if case .thing = phase { return confirmThing() }
        guard case .proposed(let proposal) = phase else { return }
        settle(proposal)
    }

    private mutating func settle(_ proposal: Proposal) {
        last = proposal.request
        lastDone = nil
        lastReminder = nil
        phase = .answered(Answer(request: proposal.request, record: proposal.record, issues: proposal.issues))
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

    mutating func reject() {
        switch phase {
        // Neither of them, so it takes another try.
        case .choosing: phase = .notice(.sayAgain([]))
        case .proposed(let proposal):
            phase = .asking(Question(kind: .newValue, request: proposal.request, issues: proposal.issues))
        case .answered(let answer):
            phase = .asking(Question(kind: .newValue, request: answer.request, issues: answer.issues))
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

    /// Another guess at the same words means something else. Call it after `hear`, before anything
    /// is done.
    ///
    /// Only what would be hard to notice or to put right is asked about. A timer or a note says
    /// what it is as it starts, and "scratch that" takes it back.
    mutating func doubt() {
        guard !isAgreed else { return }
        switch phase {
        case .answered(let answer):
            phase = .proposed(Proposal(request: answer.request, record: answer.record, issues: answer.issues))
        case .thing(.plan): isThingDoubtful = true
        case .ready(.stopTimer(let name)): phase = .suggested(Suggestion(intent: .stopTimer(name: name), issues: []))
        default: break
        }
    }

    /// Something is waiting that a yes or a no settles.
    var takesYesOrNo: Bool {
        switch phase {
        case .proposed, .suggested, .thing(.confirm): true
        default: offer != nil
        }
    }

    // MARK: Hearing

    /// The next words are a note. They are kept as they are and never read as a request.
    var isTakingNote: Bool { phase == .askingNote }

    /// True if the rules cannot make sense of this, so it is worth asking the language model
    /// what was meant. Never while something waits for a yes or an answer: there, a wrong guess
    /// could agree to something.
    func needsRewording(_ transcript: String) -> Bool {
        guard !isWaiting || isStuck, offer == nil, instead(transcript) == nil, sum(in: transcript) == nil, !CommandRules.isFiller(transcript),
            newReminder(from: transcript) == nil, alsoLookUp(transcript) == nil, whyThatMuch(transcript) == nil,
            sameFor(transcript) == nil, !(isAnswered && Self.isDoubt(transcript))
        else { return false }
        let transcript = Instead.withoutPause(transcript)
        let parsed = parser.parse(transcript)
        // Only the time is missing, so asking for it is quicker.
        if case .startNamedTimer = parsed.intent, parsed.issues == [.missingDuration] || Self.unitless(parsed) != nil { return false }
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
        let transcript = isTakingNote ? transcript : Instead.withoutPause(transcript)
        if !isTakingNote, let unit = Self.timeUnit(in: transcript) { timeUnit = unit }
        if !isTakingNote, let new = instead(transcript) {
            doInstead(new)
            return .changed
        }
        if !isTakingNote, !isWaiting || isStuck {
            if CommandRules.isFiller(transcript) {
                phase = .idle
                return .changed
            }
            if let question = alsoLookUp(transcript) {
                phase = .ready(.lookUp(question))
                lastLookUp = question
                return .changed
            }
            if isAnswered, Self.isDoubt(transcript) { return .repeatAloud }
            if let more = sameFor(transcript) {
                propose(more, [])
                return .changed
            }
            if let why = whyThatMuch(transcript) {
                phase = .done(why)
                return .changed
            }
            if let sum = sum(in: transcript) {
                phase = .done(Reply(Copy.text("sum.is", sum.question, sum.answer)))
                return .changed
            }
            if let reminder = newReminder(from: transcript) {
                phase = .ready(.remind(reminder))
                isReplacing = true
                return .changed
            }
        }
        let reworded = command.flatMap { parser.accept($0, insteadOf: transcript) }
        let parsed = reworded ?? parser.parse(transcript)
        if takesYesOrNo, let isYes = YesOrNo.read(transcript) {
            if let offer {
                if isYes { agree(to: offer) } else { phase = .idle }
            } else if isYes { confirm() } else { reject() }
            return .changed
        }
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
        // "No" right after a result means that something in it was heard wrong.
        case .reject where isAnswered: reject()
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

    /// The whole thing has to be said again, so anything else may be said as well.
    private var isStuck: Bool { if case .asking(let question) = phase { question.kind == .sayAgain } else { false } }

    private func sum(in transcript: String) -> Arithmetic.Sum? { Arithmetic.read(parser.withDigits(transcript)) }

    /// "And EDTA?" right after the molar mass of something else.
    private func alsoLookUp(_ transcript: String) -> LookUp? {
        guard let lastLookUp, !isWaiting else { return nil }
        for opening in ["and what about ", "what about ", "how about ", "and for ", "and "] where transcript.lowercased().hasPrefix(opening) {
            let subject = transcript.dropFirst(opening.count).trimmingCharacters(in: ["?", "!", ".", ",", " "])
            return parser.lookUps.isInBook(subject) ? LookUp(subject: subject, wanted: lastLookUp.wanted) : nil
        }
        return nil
    }

    /// "Are you sure?" after a sum gets the numbers again, because those are what can be wrong.
    private static func isDoubt(_ transcript: String) -> Bool {
        transcript.lowercased().contains(#/^\W*(?:wait |um |but )?(?:(?:are )?(?:you|u) sure(?: about that)?|really|is that right)\W*$/#)
    }

    /// "Same thing for 30" after "25 nanomoles to 100 micromolar" is 30 nanomoles.
    private func sameFor(_ transcript: String) -> CalculationRequest? {
        guard isAnswered, let last, let match = transcript.lowercased().firstMatch(of: #/^\W*(?:now )?(?:the )?(?:do )?(?:the )?same(?: thing)? (?:for|with) ([\w. ]+?)\W*$/#),
            let field = [Field.amount, .finalVolume, .volume].first(where: { last[$0] != nil })
        else { return nil }
        return replacing(field, in: last, with: String(match.output.1))
    }

    /// "Why that much?" about a dilution. The reason is in the numbers, so nobody has to guess it.
    private func whyThatMuch(_ transcript: String) -> Reply? {
        guard case .answered(let answer) = phase,
            transcript.lowercased().contains(#/^\W*(?:but |so |wait )?why (?:(?:is it |is that )?(?:that|so) (?:much|little|few|many)|that)\W*$/#),
            let stock = answer.record.inputs.first(where: { $0.field == .stockConcentration })?.value,
            let target = answer.record.inputs.first(where: { $0.field == .targetConcentration })?.value,
            case .volume(let part)? = answer.record.results.first(where: { $0.field == .stockVolume })?.value,
            case .volume(let total)? = answer.record.inputs.first(where: { $0.field == .finalVolume })?.value, part.baseValue > 0
        else { return nil }
        let times = (total.baseValue / part.baseValue).formatted(.number.precision(.significantDigits(1...4)))
        let words = IntentText().calculations.quantities
        return Reply(
            Copy.text("talk.whyMuch", words.screen(stock, field: .stockConcentration), times, words.screen(target, field: .targetConcentration)),
            spoken: Copy.text("talk.whyMuch", words.spoken(stock, field: .stockConcentration), times, words.spoken(target, field: .targetConcentration)))
    }

    private var isAnswered: Bool { if case .answered = phase { true } else { false } }
    private var isReady: Bool { if case .ready = phase { true } else { false } }

    private var isWaitingToAct: Bool {
        switch phase {
        case .suggested, .askingTime, .askingNote, .choosing, .thing: true
        default: false
        }
    }

    /// The last words were no answer to what was asked.
    var isUnclear: Bool {
        switch phase {
        case .proposed(let proposal): proposal.wasUnclear
        case .asking(let question): question.wasUnclear
        case .suggested(let suggestion): suggestion.wasUnclear
        case .askingTime(_, let wasUnclear): wasUnclear
        case .choosing(let readings): readings.wasUnclear
        case .thing(.ask(let question)): question.wasUnclear
        case .thing(.confirm(let proposal)): proposal.wasUnclear
        default: false
        }
    }

    private mutating func markUnclear() {
        switch phase {
        case .proposed(var proposal):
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

    /// A command goes its own way, and everything else starts something.
    mutating func begin(_ parsed: ParsedIntent) {
        if case .command(let command) = parsed.intent {
            if isWaiting { phase = .idle }
            _ = hear(command, parsed)
        } else {
            start(parsed)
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
            if case .asking = phase, !isStuck { markUnclear() } else { phase = .notice(.notUnderstood(text)) }
        case .startTimer, .startNamedTimer, .note, .timeLeft, .stopTimer, .pauseTimer, .resumeTimer, .remind: suggest(parsed)
        case .jot(let kind, let text):
            guard text.isEmpty else { return phase = .ready(parsed.intent) }
            ask(for: kind)
        case .lookUp(let question):
            lastLookUp = question
            phase = .ready(parsed.intent)
        case .readQuestions, .day, .startTimers, .open: phase = .ready(parsed.intent)
        case .thing(let request):
            isThingDoubtful = parsed.confidence < .high
            phase = .thing(.plan(request))
        case .startProtocol(let name):
            isThingDoubtful = false
            phase = .thing(.plan(ThingRequest(action: .start, kind: .savedProtocol, name: name)))
        default: phase = .notAvailable(parsed.intent)
        }
    }

    // MARK: Timers and notes

    mutating func ask(for kind: Jot) {
        phase = .askingNote
        jot = kind
    }

    /// These can be undone, and the reply says what was understood. Only stopping a timer cannot, so
    /// there a doubt is asked about.
    private mutating func suggest(_ parsed: ParsedIntent) {
        if parsed.intent == .note("") { return phase = .askingNote }
        // Asking for the time changes nothing, so the model's wording is good enough.
        if case .timeLeft = parsed.intent, parsed.issues == [.reworded] { return phase = .ready(parsed.intent) }
        if case .startNamedTimer(let name, nil) = parsed.intent, parsed.issues == [.missingDuration] {
            return phase = .askingTime(name: name, wasUnclear: false)
        }
        if case .startNamedTimer(let name, nil) = parsed.intent, let number = Self.unitless(parsed) {
            phase = .askingTime(name: name, wasUnclear: false)
            unitless = number
            return
        }
        if case .remind(let reminder) = parsed.intent {
            // "In 2 days at 9 am to split cells" left half a time in the words.
            let isPartial = ["at", "on", "in"].contains(reminder.text.split(separator: " ").first.map { $0.lowercased() })
            if parsed.issues == [.missingTime], !isPartial { return phase = .askingTime(name: reminder.text, wasUnclear: false) }
        }
        let isUndoable = if case .stopTimer = parsed.intent { false } else { true }
        phase = switch parsed.confidence {
        case .high: .ready(parsed.intent)
        case .medium where isUndoable: .ready(parsed.intent)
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
        if let number = unitless {
            // "Minutes", or another number: "no, ten".
            if let unit = Self.onlyUnit(in: transcript) {
                phase = .ready(.startNamedTimer(name: timer, duration: TimeSpan(number, unit)))
                return true
            }
            if let other = Self.unitless(parser.parse("set a timer for \(Instead.request(in: transcript) ?? transcript)")) {
                phase = .askingTime(name: timer, wasUnclear: false)
                unitless = other
                return true
            }
        }
        if let time = time(in: transcript) {
            phase = .ready(.startNamedTimer(name: timer, duration: time))
            return true
        }
        // "No, fifteen", about a time that was read back.
        guard case .suggested(let suggestion) = phase, case .startNamedTimer(_, .some) = suggestion.intent,
            let time = bareTime(in: transcript)
        else { return false }
        phase = .ready(.startNamedTimer(name: timer, duration: time))
        return true
    }

    // MARK: Building a request

    /// Works it out at once. A sum changes nothing, and the result is said with the numbers it was
    /// made from, so a wrong one can be heard. See `doubt` for when it is asked about instead.
    private mutating func propose(_ request: CalculationRequest, _ issues: [ParseIssue]) {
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
            settle(Proposal(request: request, record: try inputs.run(), issues: issues))
        } catch let error as CalculationError {
            phase = .refused(request, error)
        } catch {
            phase = .asking(Question(kind: .sayAgain, request: request, issues: issues))
        }
    }

    /// A calculation that a step asks for. Somebody has already agreed to doing it, and the result is said
    /// with the numbers from the step.
    mutating func workOut(_ request: CalculationRequest) {
        isAgreed = false
        propose(request, [])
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
            if case .field(let field)? = question.request.missing.first(where: { if case .field(let field) = $0 { request[field] != nil } else { false } }) { lastField = field }
            let added = request.known.filter { !question.request.known.contains($0) }
            propose(request, added.reduce(question.issues) { $0.settled(by: $1.value) })
        }
        return true
    }

    /// "Nope, twenty" right after "ten mils" is twenty mils.
    private func correctLast(_ request: CalculationRequest, with text: String) -> CalculationRequest? {
        // "Nah, 1 to 100" after a 1 to 50 dilution.
        if request.kind == .dilution, case .foldConcentration? = request[.stockConcentration],
            let ratio = parser.withDigits(text).lowercased().firstMatch(of: #/\b1 ?(?:to|in|:) ?(\d+(?:\.\d+)?)\b/#)
        {
            return replacing(.stockConcentration, in: request, with: "\(ratio.output.1) x")
        }
        return lastField.flatMap { replacing($0, in: request, with: text) }
    }

    /// The number may come without its unit, and then it has the old one's.
    private func replacing(_ field: Field, in request: CalculationRequest, with text: String) -> CalculationRequest? {
        guard let old = request[field] else { return nil }
        var open = request
        open.known.removeAll { $0.field == field }
        let unit = IntentText().calculations.quantities.screen(old, field: field).drop { $0.isNumber || ".,".contains($0) || $0.isWhitespace }
        guard let new = parser.answer(text, to: open) ?? parser.answer("\(text) \(unit)", to: open), new[field] != nil, new.missing == request.missing
        else { return nil }
        return new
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
        guard let request = parser.correct(target.request, with: text) ?? correctLast(target.request, with: text) else {
            phase = .asking(
                Question(kind: .sayAgain, request: target.request, issues: target.issues, wasUnclear: true))
            return
        }
        propose(request, target.issues + parsed.issues.filter { !target.issues.contains($0) })
    }
}
