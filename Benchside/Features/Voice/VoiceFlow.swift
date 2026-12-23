import Foundation
import Observation

/// Runs one exchange: listen, read back, wait for an objection, act. The decisions are in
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
    /// When the calculation goes ahead by itself. The screen draws this as a shrinking line.
    private(set) var window: ClosedRange<Date>?
    var showsPermissionIntro = false

    @ObservationIgnored let listener: any SpeechListening
    @ObservationIgnored let speaker: any Speaking
    @ObservationIgnored let phrases: [String]
    /// Nil on phones without Apple's language model. The rules then work alone.
    @ObservationIgnored let interpreter: (any Interpreting)?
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
    /// True when a timed window would be unfair, such as with VoiceOver on.
    @ObservationIgnored private let alwaysNeedsYes: @MainActor () -> Bool
    @ObservationIgnored private let spokenText = SpokenText()

    @ObservationIgnored private var work: Task<Void, Never>?
    @ObservationIgnored private var timer: Task<Void, Never>?
    @ObservationIgnored private var windowPassed = false
    /// Typed phrases get a silent answer, for a quiet room, and never open the microphone.
    @ObservationIgnored private var isSilent = false
    /// The last command came by name, so anyone in the room could have said it. It needs a yes.
    @ObservationIgnored var wasCalled = false
    /// The sound could just as well have meant something else, such as another number.
    @ObservationIgnored var isContested = false
    /// What else it could have been. Offered next to what was picked.
    @ObservationIgnored var rival: String?

    @ObservationIgnored var ending: Ending?
    /// A dump with something missing, and what.
    @ObservationIgnored var gap: (words: String, kind: Gap)?

    /// Background talk could keep the microphone reopening. After this many it waits for a tap.
    static let mostTurnsPerTap = 4

    init(
        parser: IntentParser, listener: any SpeechListening, speaker: any Speaking, phrases: [String],
        interpreter: (any Interpreting)? = nil,
        alwaysNeedsYes: @escaping @MainActor () -> Bool = { false },
        wait: @escaping @MainActor (Wait) async -> Void = { try? await Task.sleep(for: $0.duration) }
    ) {
        conversation = Conversation(parser: parser)
        self.listener = listener
        self.speaker = speaker
        self.phrases = phrases
        self.interpreter = interpreter
        self.alwaysNeedsYes = alwaysNeedsYes
        self.wait = wait
    }

    // MARK: What the person does

    func tapTarget() {
        switch activity {
        case .preparing: break
        case .listening: finishListening()
        case .speaking:
            // Whatever was cut off may not have been heard, so it no longer goes ahead alone.
            conversation.requireYes()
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

    /// Typing takes longer than the window, so starting to type stops the clock.
    func typingStarted() {
        guard case .proposed = conversation.phase else { return }
        stopEverything()
        conversation.requireYes()
        resumeWaiting()
    }

    func confirm() { press { $0.confirm() } }
    func reject() { press { $0.reject() } }
    func cancel() { press { $0.cancel() } }

    /// The app went to the background. Nothing may happen that the person cannot see.
    func leaveScreen() {
        isAway = true
        // The microphone is already closed while he speaks up, and `restart` leaves it closed.
        if isSpeakingUp { conversation.requireYes() } else { closeMicrophone() }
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

    func closeMicrophone() {
        stopEverything()
        conversation.requireYes()
    }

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
            await flow.takeTurn(canGoAhead: false, turnsLeft: Self.mostTurnsPerTap)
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
        window = nil
        listener.cancel()
        speaker.stop()
        listener.release()
        activity = .still
        // Whatever cut him off, nobody waits for the rest.
        if isSpeakingUp { endSpeakingUp() }
    }

    func stop(with problem: ListenProblem) {
        self.problem = problem
        // Without a microphone there is no way to say no, so silence must not mean yes.
        conversation.requireYes()
    }

    /// Reads the phase aloud, then waits for whatever it needs.
    func present(turnsLeft: Int) async {
        doWhatWasAsked()
        if alwaysNeedsYes() || wasCalled { conversation.requireYes() }
        if !isSilent, let line = spokenText.line(for: conversation) {
            spokeUp = nil
            activity = .speaking
            await speaker.speak(line)
            guard !Task.isCancelled else { return }
        }
        activity = .still
        switch conversation.phase {
        case .proposed(let proposal) where !proposal.needsYes:
            if isSilent {
                openWindow()
                await wait(.sayNo)
                guard !Task.isCancelled else { return }
                await goAhead()
            } else {
                await takeTurn(canGoAhead: true, turnsLeft: turnsLeft)
            }
        case .proposed, .asking, .suggested, .askingTime, .askingNote, .choosing, .thing:
            if !isSilent, turnsLeft > 0 { await takeTurn(canGoAhead: false, turnsLeft: turnsLeft) }
        case .done(let reply) where reply.offer != nil || !reply.rest.isEmpty:
            if !isSilent, turnsLeft > 0 { await takeTurn(canGoAhead: false, turnsLeft: turnsLeft) }
        default: break
        }
    }

    private func goAhead() async {
        window = nil
        conversation.timeToObjectPassed()
        await present(turnsLeft: 0)
    }

    private func openWindow() {
        // The line on screen starts and ends with the wait it stands for.
        let now = Date.now
        window = now...now.addingTimeInterval(Double(Wait.sayNo.duration.components.seconds))
    }

    func takeTurn(canGoAhead: Bool, turnsLeft: Int) async {
        let heard = await listen(canGoAhead: canGoAhead)
        guard !Task.isCancelled else { return }
        window = nil
        switch heard {
        case .words(let text):
            await understand(text)
            guard !Task.isCancelled else { return }
            await present(turnsLeft: turnsLeft - 1)
        case .windowPassed: await goAhead()
        case .nothing:
            // A yes or an answer can still come from a tap, so silence there is not a problem.
            switch conversation.phase {
            case .proposed, .asking: conversation.requireYes()
            // It was only an offer.
            case .done: break
            // Called by name and then nothing: most likely nobody meant to.
            default: if !wasCalled { problem = .noSpeech }
            }
        case .problem(let problem): stop(with: problem)
        }
    }

    // MARK: Listening

    private enum Heard {
        case words(String), nothing, windowPassed, problem(ListenProblem)
    }

    private func listen(canGoAhead: Bool) async -> Heard {
        var text = ""
        isContested = false
        rival = nil
        ending = nil
        windowPassed = false
        activity = .listening("")
        warmUpInterpreter()
        speaker.getReady()
        if canGoAhead { openWindow() }
        let stream = listener.listen(for: phrases + (things?.names ?? []), isHandsFree: isHandsFree)
        startTimer(canGoAhead ? .sayNo : .noSpeech) { flow in
            flow.windowPassed = canGoAhead
            flow.listener.cancel()
        }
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
                    conversation.requireYes()
                    break
                }
                if !transcript.text.isEmpty, transcript.text != text {
                    text = transcript.text
                    activity = .listening(text)
                    // The first sound of a "no" stops the clock. It does not wait for the word.
                    window = nil
                    conversation.requireYes()
                    if ending == nil { startTimer(isDump(text) ? .thinking : .silence) { $0.finishListening() } }
                }
                if transcript.isFinal { break }
            }
        } catch ListenProblem.noSpeech {
            return text.isEmpty ? .nothing : .words(text)
        } catch {
            // What was already said of a dump is worth more than the reason it stopped.
            guard !text.isEmpty, isDump(text) else { return .problem(error as? ListenProblem ?? .stopped) }
            gap = (text, .ending)
            return .words(text)
        }
        if !text.isEmpty {
            limit.cancel()
            return .words(await restOfDump(after: text))
        }
        return windowPassed ? .windowPassed : .nothing
    }

    /// While something waits for an answer, "no" is most likely a no.
    var canRepair: Bool { !conversation.isWaiting && conversation.offer == nil }

    /// A note keeps the likeliest words. The parser would look for a request in them.
    private func pick(from transcript: Transcript) -> IntentParser.Pick? {
        let pick = conversation.parser.pick(fromEach: transcript.readings, names: things?.names ?? [], canRepair: canRepair)
        if conversation.isTakingNote { return .init(text: transcript.text, isContested: pick?.isContested ?? false) }
        return pick
    }

    func finishListening(_ reason: Ending = .person) {
        guard case .listening = activity else { return }
        ending = ending ?? reason
        // Tapping to finish without a word is not a yes either.
        conversation.requireYes()
        window = nil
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
