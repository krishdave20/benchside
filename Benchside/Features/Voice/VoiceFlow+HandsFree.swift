import Foundation

/// Hands-free: wait for "Hey Erlen", take the command, talk it through, wait again.
extension VoiceFlow {
    /// A phone call or a headset can stop the microphone. This many tries in a row, then it
    /// says so, because looking as if it listens would be worse.
    private static let mostRestarts = 3
    private static let lateAnswerTime: TimeInterval = 45
    private static let lateValueTime: TimeInterval = 20

    /// Steps have a bar of their own, so waiting is fine there whatever opened them.
    var mayWait: Bool { !isForOneExchange || front == .steps }

    // MARK: Turning it on and off

    func setHandsFree(_ isOn: Bool) {
        guard isOn != isHandsFree else { return }
        isHandsFree = isOn
        if isOn { isAway = false }
        if !isOn {
            // Only the waiting stops. An exchange that is under way finishes by itself.
            if activity == .waiting { stopEverything() }
        } else if listener.hasToAskPermission {
            showsPermissionIntro = true
        } else if activity == .still, mayWait {
            startWaiting()
        }
    }

    /// The Bench screen is in front again. `isOn` is what the person chose last time.
    func returnToScreen(handsFree isOn: Bool) {
        isAway = false
        guard isOn, !listener.hasToAskPermission else { return }
        isHandsFree = true
        resumeWaiting()
    }

    /// The one-tap mute. The microphone closes at once, even in the middle of an exchange. What
    /// was on screen stays there and needs a yes. Tapping the target still works, because that is
    /// a clear request to listen.
    func setMuted(_ isOn: Bool) {
        guard isOn != isMuted else { return }
        isMuted = isOn
        if isOn { closeMicrophone() } else { resumeWaiting() }
    }

    /// For a screen that plays its own sound. Nothing starts waiting until it lets go.
    func setHeld(_ isOn: Bool, by holder: Holder = .voices) {
        let wasHeld = isHeld
        if isOn { holders.insert(holder) } else { holders.remove(holder) }
        guard isHeld != wasHeld else { return }
        if isOn { closeMicrophone() } else { resumeWaiting() }
    }

    /// Waits for the name again if it should be doing that and is not. Safe to call at any time.
    func resumeWaiting() {
        guard isHandsFree, mayWait, !isMuted, !isHeld, !isAway, !listener.hasToAskPermission, activity == .still else { return }
        startWaiting()
    }

    func startWaiting() {
        restart(silent: false) { flow in
            // Muted before this began, so there is nothing to get ready.
            guard !Task.isCancelled else { return }
            flow.activity = .preparing
            if let problem = await flow.listener.prepare(), !Task.isCancelled { flow.stop(with: problem) }
            // `restart` goes on to `waitForName` once this returns.
        }
    }

    // MARK: Waiting

    /// Runs until hands-free is turned off, the task is cancelled or the microphone fails.
    func waitForName() async {
        // These two are about the last attempt, and waiting is a new one.
        if problem == .stopped || problem == .noSpeech { problem = nil }
        var failures = 0
        while isHandsFree, mayWait, !isMuted, !isHeld, problem == nil, !Task.isCancelled {
            switch await listenForName() {
            case .called(let command):
                failures = 0
                await answer(command)
                if problem == .stopped { problem = nil }
            case .nobody: failures = 0
            case .problem(.noSpeech): await wait(.reopen)
            case .problem(let problem):
                failures += 1
                guard problem == .stopped, failures < Self.mostRestarts else { return stop(with: problem) }
                await wait(.reopen)
            }
        }
    }

    /// The question is still on screen and fresh in mind.
    private var isStillAsking: Bool {
        guard conversation.takesYesOrNo, let askedAt else { return false }
        return askedAt.timeIntervalSinceNow > -Self.lateAnswerTime
    }

    /// A number, a unit or a time that was asked for, said a little late. Not for a name or a place, which
    /// could be anything somebody says to somebody else.
    private var isStillAskingForValue: Bool {
        guard let askedAt, askedAt.timeIntervalSinceNow > -Self.lateValueTime else { return false }
        return switch conversation.phase {
        case .asking, .askingTime: true
        default: false
        }
    }

    private enum Call {
        case called(String), nobody, problem(ListenProblem)
    }

    /// What is heard without the name stays in this function. It is never shown, kept or logged.
    private func listenForName() async -> Call {
        var command: String?
        /// A yes or no without the name, a little after he asked.
        var lateAnswer: String?
        isContested = false
        rival = nil
        ending = nil
        activity = .waiting
        let stream = listener.listen(for: WakeName.phrases + phrases + (things?.names ?? []), isHandsFree: true)
        // The recognizer has a time limit, so it is stopped and started again before that.
        func startOver() -> Task<Void, Never> {
            startLimit { if $0.activity == .waiting { $0.listener.cancel() } else { $0.finishListening(.limit) } }
        }
        var limit = startOver()
        defer {
            limit.cancel()
            stopTimer()
        }
        do {
            for try await transcript in stream {
                guard !Task.isCancelled else { return .nobody }
                if !transcript.text.isEmpty { lastTalk = .now }
                // Later guesses can lose the name again. The last one that had it stands.
                let commands = transcript.readings.map { guesses in
                    guesses.compactMap { WakeName.command(in: Echo.removed(from: $0), wasHeard: transcript.hasName) }
                }
                if let pick = conversation.parser.pick(fromEach: commands, names: things?.names ?? [], canRepair: canRepair) {
                    // Also when the words are the same, because other guesses may have joined them.
                    isContested = pick.isContested
                    rival = pick.rival
                    if pick.text != command {
                        if command == nil {
                            // The time spent waiting for the name is not theirs.
                            limit.cancel()
                            limit = startOver()
                        }
                        command = pick.text
                        activity = .listening(pick.text)
                        if ending == nil { startTimer(pause(after: pick.text)) { $0.finishListening() } }
                    }
                }
                if command == nil, isStillAsking {
                    if let isYes = YesOrNo.read(transcript.readings) {
                        if lateAnswer == nil { startTimer(.quick) { $0.finishListening() } }
                        lateAnswer = isYes ? "yes" : "no"
                        activity = .listening(transcript.text)
                    } else if lateAnswer != nil, !transcript.text.isEmpty {
                        // It went on, so it was meant for somebody else.
                        lateAnswer = nil
                        stopTimer()
                        activity = .waiting
                    }
                }
                if command == nil, isStillAskingForValue {
                    if let answer = answer(in: transcript.readings) {
                        if lateAnswer != answer.text { startTimer(.silence) { $0.finishListening() } }
                        lateAnswer = answer.text
                        isContested = answer.isContested
                        rival = answer.rival
                        activity = .listening(transcript.text)
                    } else if lateAnswer != nil, !transcript.text.isEmpty {
                        lateAnswer = nil
                        isContested = false
                        rival = nil
                        stopTimer()
                        activity = .waiting
                    }
                }
                if transcript.isFinal { break }
            }
        } catch {
            guard let command else { return .problem(error as? ListenProblem ?? .stopped) }
            if isDump(command) { gap = (command, .ending) }
            return .called(command)
        }
        if command == nil, let lateAnswer { return .called(lateAnswer) }
        guard let command else { return .nobody }
        limit.cancel()
        return .called(await restOfDump(after: command))
    }

    private func answer(_ command: String) async {
        guard !Task.isCancelled else { return }
        wasCalled = true
        guard !command.isEmpty else {
            activity = .speaking
            await speaker.speak(chooseWay(Copy.ways("handsFree.goAhead")) ?? "")
            guard !Task.isCancelled else { return }
            return await takeTurn(turnsLeft: Self.mostTurnsPerTap)
        }
        await understand(command)
        guard !Task.isCancelled else { return }
        await present(turnsLeft: Self.mostTurnsPerTap)
    }
}
