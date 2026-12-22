/// Hands-free: wait for "Hey Benchside", take the command, talk it through, wait again.
extension VoiceFlow {
    /// A phone call or a headset can stop the microphone. This many tries in a row, then it
    /// says so, because looking as if it listens would be worse.
    private static let mostRestarts = 3

    // MARK: Turning it on and off

    func setHandsFree(_ isOn: Bool) {
        guard isOn != isHandsFree else { return }
        isHandsFree = isOn
        if !isOn {
            // Only the waiting stops. An exchange that is under way finishes by itself.
            if activity == .waiting { stopEverything() }
        } else if listener.hasToAskPermission {
            showsPermissionIntro = true
        } else if activity == .still {
            startWaiting()
        }
    }

    /// The Bench screen is in front again. `isOn` is what the person chose last time.
    func returnToScreen(handsFree isOn: Bool) {
        guard isOn, !listener.hasToAskPermission, activity == .still else { return }
        isHandsFree = true
        startWaiting()
    }

    func startWaiting() {
        restart(silent: false) { flow in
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
        while isHandsFree, problem == nil, !Task.isCancelled {
            // Whatever is still on screen was left there. Only a yes may finish it.
            conversation.requireYes()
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

    private enum Call {
        case called(String), nobody, problem(ListenProblem)
    }

    /// What is heard without the name stays in this function. It is never shown, kept or logged.
    private func listenForName() async -> Call {
        var command: String?
        activity = .waiting
        let stream = listener.listen(for: WakeName.phrases + phrases, isHandsFree: true)
        // The recognizer has a time limit, so it is stopped and started again before that.
        let limit = Task { [weak self, wait] in
            await wait(.longest)
            guard !Task.isCancelled, let self else { return }
            if self.activity == .waiting { self.listener.cancel() } else { self.finishListening() }
        }
        defer {
            limit.cancel()
            stopTimer()
        }
        do {
            for try await transcript in stream {
                guard !Task.isCancelled else { return .nobody }
                // Later guesses can lose the name again. The last one that had it stands.
                if let words = WakeName.command(in: transcript.text), words != command {
                    command = words
                    activity = .listening(words)
                    startTimer(.silence) { $0.finishListening() }
                }
                if transcript.isFinal { break }
            }
        } catch {
            guard let command else { return .problem(error as? ListenProblem ?? .stopped) }
            return .called(command)
        }
        return command.map { .called($0) } ?? .nobody
    }

    private func answer(_ command: String) async {
        guard !Task.isCancelled else { return }
        wasCalled = true
        guard !command.isEmpty else {
            activity = .speaking
            await speaker.speak(Copy.text("handsFree.goAhead"))
            guard !Task.isCancelled else { return }
            return await takeTurn(canGoAhead: false, turnsLeft: Self.mostTurnsPerTap)
        }
        activity = .preparing
        _ = conversation.hear(command)
        await present(turnsLeft: Self.mostTurnsPerTap)
    }
}
