import Foundation
import Observation

/// Runs one exchange: listen, act, say what was done, and listen for what comes next. The decisions are in
/// `Conversation`. This class handles the order of sound, silence and time.
@MainActor @Observable final class VoiceFlow {
    enum Activity: Equatable {
        case still, preparing, speaking
        /// Hands-free, listening for the app's name and nothing else.
        case waiting
        /// Holds what has been heard so far.
        case listening(String)
    }

    /// A screen that shows what was heard and read back.
    enum Place { case bench, steps }

    var conversation: Conversation
    // Set only here and in `VoiceFlow+HandsFree.swift`, which is why these are not private.
    var activity: Activity = .still
    var problem: ListenProblem?
    var isHandsFree = false
    /// Hands-free stays on, but the microphone is off until this is undone.
    var isMuted = false
    /// Another screen is using the sound, such as the voice previews. Separate from mute, so that
    /// closing that screen cannot undo what the person chose.
    var isHeld: Bool { !holders.isEmpty }
    /// One page can open on top of another, and the lower one letting go must not open the microphone.
    var holders: Set<Holder> = []
    enum Holder { case voices, readAloud }
    /// The app is in the background, or on a tab without the read-back.
    @ObservationIgnored var isAway = false
    /// The microphone was opened with a tap on a tab where nothing else may listen.
    @ObservationIgnored var isForOneExchange = false
    /// Every screen with the read-back that is open, the one in front last.
    private(set) var places: [Place] = []
    var showsPermissionIntro = false

    @ObservationIgnored let listener: any SpeechListening
    @ObservationIgnored let speaker: any Speaking
    @ObservationIgnored let phrases: [String]
    /// Nil on phones without Apple's language model. The rules then work alone.
    @ObservationIgnored let interpreter: (any Interpreting)?
    /// Chats about what is going on. Nil on phones without Apple's language model.
    @ObservationIgnored let talker: (any Talking)?
    /// What is going on at the bench right now, one fact each, and what the book has on what was said.
    @ObservationIgnored var scene: (@MainActor (String) -> [String])?
    /// The last few things that were said, both ways. Only in memory.
    @ObservationIgnored var earlier: [TalkGuide.Turn] = []
    @ObservationIgnored var earlierEnded: Date?
    /// The last words that were understood, until they have an answer.
    @ObservationIgnored var lastHeard: String?
    /// Does what is asked for that is not a calculation. Nil if it can't, and the app says so.
    @ObservationIgnored var carryOut: (@MainActor (Intent) -> Conversation.Reply?)?
    /// How to take back what `carryOut` just made. Nil if nothing was made.
    @ObservationIgnored var takeBackLast: (@MainActor () -> (@MainActor () -> Conversation.Reply)?)?
    /// Takes back the timer or note that "no, fifteen" would replace.
    @ObservationIgnored var replaceable: (@MainActor () -> Conversation.Reply)?
    /// What he last said without being asked, for "say that again".
    @ObservationIgnored var spokeUp: (text: String, at: Date)?
    /// The features that keep things, such as bottles and locations.
    @ObservationIgnored var things: (any ThingHandler)?
    /// Takes back the last change, for "scratch that". Gone as soon as something else is done.
    @ObservationIgnored var undo: (@MainActor () -> Conversation.Reply)?
    /// Steps through protocols.
    @ObservationIgnored var guide: StepGuide?
    /// Picks one of the ways to say the same thing.
    @ObservationIgnored var chooseWay: @MainActor ([String]) -> String? = { $0.first }
    /// Told once about each calculation that went ahead, whichever screen is in front.
    @ObservationIgnored var didAnswer: (@MainActor (Conversation.Answer) -> Void)?
    @ObservationIgnored var toldAnswer: Conversation.Answer?
    /// The last sound of anybody talking near the open microphone. Never what was said.
    @ObservationIgnored var lastTalk: Date?
    /// He speaks without having been asked.
    @ObservationIgnored var isSpeakingUp = false
    @ObservationIgnored var speakingUpEnded: Once?
    /// "Not now."
    @ObservationIgnored var quiet: (@MainActor () -> Void)?
    @ObservationIgnored let wait: @MainActor (Wait) async -> Void
    @ObservationIgnored private let spokenText = SpokenText()

    @ObservationIgnored private var work: Task<Void, Never>?
    @ObservationIgnored private var timer: Task<Void, Never>?
    /// Typed phrases get a silent answer, for a quiet room, and never open the microphone.
    @ObservationIgnored private var isSilent = false
    /// The last command came by name and not from a tap.
    @ObservationIgnored var wasCalled = false
    /// The sound could just as well have meant something else, such as another number.
    @ObservationIgnored var isContested = false
    /// What else it could have been. Offered next to what was picked.
    @ObservationIgnored var rival: String?

    @ObservationIgnored var ending: Ending?
    /// A dump with something missing, and what.
    @ObservationIgnored var gap: (words: String, kind: Gap)?

    /// When he last asked something. The answer may come a little late, without the name.
    @ObservationIgnored var askedAt: Date?

    /// Background talk could keep the microphone reopening. After this many it waits for a tap.
    static let mostTurnsPerTap = 12
    /// How often in a row he asks again because something else was said.
    private static let mostUnclear = 2
    @ObservationIgnored private var unclear = 0
    /// How often the microphone is opened for one answer if it stops by itself.
    private static let mostTries = 3

    init(
        parser: IntentParser, listener: any SpeechListening, speaker: any Speaking, phrases: [String],
        interpreter: (any Interpreting)? = nil, talker: (any Talking)? = nil,
        wait: @escaping @MainActor (Wait) async -> Void = { try? await Task.sleep(for: $0.duration) }
    ) {
        conversation = Conversation(parser: parser)
        self.listener = listener
        self.speaker = speaker
        self.phrases = phrases
        self.interpreter = interpreter
        self.talker = talker
        self.wait = wait
    }

    // MARK: What the person does

    func tapTarget() {
        switch activity {
        case .preparing: break
        case .listening: finishListening()
        case .speaking:
            speaker.stop()
        case .still, .waiting:
            if listener.hasToAskPermission {
                showsPermissionIntro = true
            } else {
                startListening()
            }
        }
    }

    func acceptPermissionIntro() {
        showsPermissionIntro = false
        if isHandsFree, mayWait { startWaiting() } else { startListening() }
    }

    func declinePermissionIntro() {
        showsPermissionIntro = false
        isHandsFree = false
    }

    func submit(typed text: String) {
        let text = text.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !text.isEmpty else { return }
        wasCalled = false
        isContested = false
        rival = nil
        restart(silent: true) { flow in
            await flow.understand(text)
            guard !Task.isCancelled else { return }
            await flow.present(turnsLeft: 0)
        }
    }

    func confirm() { press { $0.confirm() } }
    func reject() { press { $0.reject() } }
    func cancel() { press { $0.cancel() } }

    /// The app went to the background. Nothing may happen that the person cannot see.
    func leaveScreen() {
        isAway = true
        // The microphone is already closed while he speaks up, and `restart` leaves it closed.
        if !isSpeakingUp { closeMicrophone() }
    }

    var front: Place? { places.last }

    /// A screen with the read-back opened, maybe on top of another one.
    func enter(_ place: Place, handsFree isOn: Bool) {
        places.removeAll { $0 == place }
        places.append(place)
        returnToScreen(handsFree: isOn)
    }

    /// The microphone stays open if another such screen is still there.
    func leave(_ place: Place) {
        places.removeAll { $0 == place }
        if places.isEmpty { leaveScreen() } else if activity == .waiting, !mayWait { stopEverything() }
    }

    func closeMicrophone() { stopEverything() }

    func press(_ change: @escaping (inout Conversation) -> Void) {
        restart(silent: isSilent) { flow in
            change(&flow.conversation)
            await flow.present(turnsLeft: flow.isSilent || flow.isMuted ? 0 : Self.mostTurnsPerTap)
        }
    }

    // MARK: Running

    private func startListening() {
        wasCalled = false
        restart(silent: false) { flow in
            // Stopped before this began, so there is nothing to get ready.
            guard !Task.isCancelled else { return }
            flow.activity = .preparing
            if let problem = await flow.listener.prepare() {
                if !Task.isCancelled { flow.stop(with: problem) }
                return
            }
            guard !Task.isCancelled else { return }
            await flow.takeTurn(turnsLeft: Self.mostTurnsPerTap)
        }
    }

    func restart(silent: Bool, _ body: @escaping @MainActor (VoiceFlow) async -> Void) {
        stopEverything()
        isSilent = silent
        problem = nil
        work = Task { [weak self] in
            guard let self else { return }
            await body(self)
            // A cancelled task has been replaced, and its successor owns the state now.
            guard !Task.isCancelled else { return }
            if self.isHandsFree, self.mayWait, !self.isMuted, !self.isHeld, !self.isAway { await self.waitForName() }
            guard !Task.isCancelled else { return }
            self.activity = .still
            self.listener.release()
        }
    }

    func stopEverything() {
        work?.cancel()
        work = nil
        timer?.cancel()
        listener.cancel()
        speaker.stop()
        listener.release()
        activity = .still
        // Whatever cut him off, nobody waits for the rest.
        if isSpeakingUp { endSpeakingUp() }
    }

    func stop(with problem: ListenProblem) { self.problem = problem }

    /// Reads the phase aloud, then waits for whatever it needs.
    func present(turnsLeft: Int) async {
        doWhatWasAsked()
        let line = spokenText.line(for: conversation)
        rememberExchange(line)
        if !isSilent, let line = chooseWay(spokenText.ways(for: conversation)) {
            spokeUp = nil
            activity = .speaking
            await speaker.speak(line)
            guard !Task.isCancelled else { return }
        }
        activity = .still
        guard !isSilent, turnsLeft > 0 else { return }
        if conversation.isWaiting {
            askedAt = .now
            await takeTurn(turnsLeft: turnsLeft)
        } else if canFollowUp {
            await takeTurn(isFollowUp: true, turnsLeft: turnsLeft)
        }
    }

    /// Something was done or answered, so "no, fifteen", "scratch that" or the next thing may come
    /// right after it, without a tap and without the name.
    private var canFollowUp: Bool {
        switch conversation.phase {
        case .answered, .done, .refused, .notAvailable, .notice: true
        default: false
        }
    }

    func takeTurn(isFollowUp: Bool = false, turnsLeft: Int) async {
        var heard = await listen(isFollowUp: isFollowUp)
        // Going from his voice to the microphone can stop it once or twice. That is no reason to leave
        // somebody talking to a phone that no longer listens.
        var tries = 1
        while case .problem(.stopped) = heard, tries < Self.mostTries, !Task.isCancelled {
            tries += 1
            await wait(.reopen)
            guard !Task.isCancelled else { return }
            heard = await listen(isFollowUp: isFollowUp)
        }
        // He asked something, and thinking about it can take longer than one wait.
        if case .nothing = heard, conversation.isWaiting, !Task.isCancelled { heard = await listen(isFollowUp: isFollowUp) }
        guard !Task.isCancelled else { return }
        switch heard {
        case .words(let text):
            let before = conversation
            await understand(text, isFollowUp: isFollowUp)
            guard !Task.isCancelled else { return }
            // Nobody was asked anything, so this was most likely said to somebody else.
            if isFollowUp, case .notice(.notUnderstood) = conversation.phase {
                conversation = before
                activity = .still
                return
            }
            unclear = conversation.isUnclear ? unclear + 1 : 0
            // Other people are talking. The question stays on screen.
            if unclear > Self.mostUnclear { return activity = .still }
            await present(turnsLeft: turnsLeft - 1)
        case .nothing:
            // An answer can still come from a tap, or a little later. Nobody has to follow up.
            // Called by name and then nothing: most likely nobody meant to.
            if !isFollowUp, !conversation.isWaiting, !wasCalled { problem = .noSpeech }
        case .problem(let problem): stop(with: problem)
        }
    }

    // MARK: Listening

    private enum Heard {
        case words(String), nothing, problem(ListenProblem)
    }

    private func listen(isFollowUp: Bool) async -> Heard {
        var text = ""
        isContested = false
        rival = nil
        ending = nil
        activity = .listening("")
        warmUpInterpreter()
        speaker.getReady()
        let stream = listener.listen(for: hints, isHandsFree: isHandsFree)
        startTimer(isFollowUp ? .followUp : .noSpeech) { $0.listener.cancel() }
        let limit = startLimit { $0.finishListening(.limit) }
        defer {
            limit.cancel()
            timer?.cancel()
        }
        do {
            for try await transcript in stream {
                guard !Task.isCancelled else { return .nothing }
                if transcript.isFinal, let pick = pick(from: transcript), !pick.text.isEmpty {
                    text = pick.text
                    isContested = pick.isContested
                    rival = pick.rival
                    break
                }
                if !transcript.text.isEmpty, transcript.text != text {
                    text = transcript.text
                    activity = .listening(text)
                    if ending == nil { startTimer(pause(after: text)) { $0.finishListening() } }
                }
                if transcript.isFinal { break }
            }
        } catch ListenProblem.noSpeech {
            return text.isEmpty ? .nothing : .words(text)
        } catch {
            // What was already said of a dump is worth more than the reason it stopped.
            // So is an answer that was already complete.
            if !text.isEmpty, answer(in: [[text]]) != nil { return .words(text) }
            guard !text.isEmpty, isDump(text) else { return .problem(error as? ListenProblem ?? .stopped) }
            gap = (text, .ending)
            return .words(text)
        }
        if !text.isEmpty {
            limit.cancel()
            return .words(await restOfDump(after: text))
        }
        return .nothing
    }

    /// What the recognizer is told to expect. A yes is so short that it is easily missed.
    private var hints: [String] {
        (conversation.takesYesOrNo ? ["yes", "yeah", "yup", "no", "nope", "nah"] : []) + phrases + (things?.names ?? [])
    }

    /// How long a silence ends it. Something that is complete needs less time than something that
    /// may go on, such as the words of a note.
    func pause(after text: String) -> Wait {
        if isDump(text) { return .thinking }
        if conversation.isTakingNote { return .silence }
        // "No" may go on with "fifteen".
        if conversation.takesYesOrNo, YesOrNo.read(text) == true { return .quick }
        let parsed = conversation.parser.parse(text)
        guard parsed.confidence == .high else { return .silence }
        return switch parsed.intent {
        case .calculate, .repeatCalculation, .timeLeft, .stopTimer: .quick
        case .command(let command) where ![.reject, .confirm, .gotIt, .back].contains(command): .quick
        default: .silence
        }
    }

    /// While something waits for an answer, "no" is most likely a no.
    var canRepair: Bool { !conversation.isWaiting && conversation.offer == nil }

    /// A note keeps the likeliest words. The parser would look for a request in them.
    private func pick(from transcript: Transcript) -> IntentParser.Pick? {
        let readings = transcript.readings.map { $0.map(Echo.removed) }
        if conversation.takesYesOrNo, let isYes = YesOrNo.read(readings) {
            return .init(text: isYes ? "yes" : "no", isContested: false)
        }
        if let answer = answer(in: readings) { return answer }
        let pick = conversation.parser.pick(fromEach: readings, names: things?.names ?? [], canRepair: canRepair)
        if conversation.isTakingNote { return .init(text: transcript.text, isContested: pick?.isContested ?? false) }
        return pick
    }

    /// The guess that answers what he asked. The parser alone does not know the question, and would
    /// rather have a guess that looks like a new request.
    func answer(in readings: [[String]]) -> IntentParser.Pick? {
        // A yes and a no have a stricter reading of their own.
        guard conversation.isWaiting, !conversation.isTakingNote, !conversation.takesYesOrNo else { return nil }
        let answers = readings.compactMap { $0.first(where: settles) }
        guard let first = answers.first else { return nil }
        // The two recognizers heard different answers, such as fifteen and fifty. Then it is read back.
        let other = answers.dropFirst().first { phase(after: $0) != phase(after: first) }
        return .init(text: first, isContested: other != nil, rival: other)
    }

    private func settles(_ text: String) -> Bool {
        guard conversation.isWaiting, !conversation.isTakingNote else { return false }
        var next = conversation
        _ = next.hear(text)
        if case .notice(.notUnderstood) = next.phase { return false }
        return !next.isUnclear && next.phase != conversation.phase
    }

    private func phase(after text: String) -> Conversation.Phase {
        var next = conversation
        _ = next.hear(text)
        return next.phase
    }

    func finishListening(_ reason: Ending = .person) {
        guard case .listening = activity else { return }
        ending = ending ?? reason
        listener.finish()
        startTimer(.finalTranscript) { $0.listener.cancel() }
    }

    func stopTimer() { timer?.cancel() }

    /// The recognizer has a time limit of its own, so this comes a little earlier.
    func startLimit(_ action: @escaping @MainActor (VoiceFlow) -> Void) -> Task<Void, Never> {
        Task { [weak self, wait] in
            await wait(.longest)
            if !Task.isCancelled, let self { action(self) }
        }
    }

    func startTimer(_ kind: Wait, then action: @escaping @MainActor (VoiceFlow) -> Void) {
        timer?.cancel()
        timer = Task { [weak self, wait] in
            await wait(kind)
            guard !Task.isCancelled, let self else { return }
            action(self)
        }
    }
}
