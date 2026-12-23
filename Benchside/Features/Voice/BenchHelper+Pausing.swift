/// Pausing and resuming a timer. "Stop" pauses too: nothing is lost if it was misheard.
struct TimerRequest: Equatable {
    /// The value is what marks the request. It has a dot, so it can never be something a person said.
    enum Act: String { case pause = "timer.pause", resume = "timer.resume" }

    let act: Act
    let name: String?

    init?(_ intent: Intent) {
        switch intent {
        case .stopTimer(let name), .pauseTimer(let name): (act, self.name) = (.pause, name)
        case .resumeTimer(let name): (act, self.name) = (.resume, name)
        case .command(.pause): (act, name) = (.pause, nil)
        case .command(.resume): (act, name) = (.resume, nil)
        default: return nil
        }
    }

    init?(_ request: ThingRequest) {
        guard request.action == .change, request.kind == nil, case .words(let mark)? = request.details[.text],
            let act = Act(rawValue: mark)
        else { return nil }
        (self.act, name) = (act, request.name)
    }

    var thing: ThingRequest { ThingRequest(action: .change, name: name, details: [.text: .words(act.rawValue)]) }
}

/// The voice code asks which timer is meant, the same way as for bottles.
extension BenchHelper: ThingHandler {
    var kinds: Set<ThingRequest.Kind> { [] }
    /// Listened for, and what a name that was misheard is compared with.
    var names: [String] { board.timers.runs.compactMap(\.name) }

    private enum Target {
        case one(TimerRun)
        /// The name fits none, and there is only this one.
        case maybe(TimerRun)
        case several([TimerRun])
        /// Nothing to pause or resume. Holds the timer that was meant, if there is one.
        case nothing(TimerRun?)

        init(_ runs: [TimerRun]) {
            self = switch runs.count {
            case 0: .nothing(nil)
            case 1: .one(runs[0])
            default: .several(runs)
            }
        }
    }

    private func target(_ request: TimerRequest, picked: TimerRun.ID?) -> Target {
        if let picked { return board.timers[picked].map { .one($0) } ?? .nothing(nil) }
        let fits = board.timers.runs.filter { run in
            let phase = run.phase(at: now())
            return request.act == .resume ? phase == .paused : phase == .running || phase == .holding
        }
        if request.name != nil {
            switch TimerSet(runs: fits).find(request.name, at: now()) {
            case .one(let id): return Target(fits.filter { $0.id == id })
            case .several(let ids): return .several(fits.filter { ids.contains($0.id) })
            case .none: break
            }
            // "Pause the gel" when the gel is paused already.
            if case .one(let id) = board.timers.find(request.name, at: now()) { return .nothing(board.timers[id]) }
            if fits.count == 1 { return .maybe(fits[0]) }
        }
        return Target(fits)
    }

    func plan(_ request: ThingRequest) -> ThingPlan? {
        readBack = nil
        guard let asked = TimerRequest(request) else { return nil }
        switch target(asked, picked: request.picked[.name]) {
        case .one, .nothing: return .ready(readBack: "", needsYes: false)
        case .maybe(let run):
            readBack = run.id
            let name = timers.name(run.name)
            return .ready(readBack: Copy.text(asked.act == .pause ? "understood.pause" : "understood.resume", name) + ".", needsYes: true)
        case .several(let runs):
            return .which(.name, runs.map { run in
                let name = timers.name(run.name)
                guard let left = left(run) else { return .init(id: run.id, label: name) }
                return .init(
                    id: run.id, label: Copy.text("said.left.choice", name, screen(left)),
                    spoken: Copy.text("said.left.choice", name, spoken(left)))
            })
        }
    }

    struct Changed: Error {}

    func carryOut(_ request: ThingRequest) throws -> ThingOutcome {
        guard let asked = TimerRequest(request) else { throw Changed() }
        switch target(asked, picked: request.picked[.name]) {
        case .one(let run): return change(run, asked.act)
        case .maybe(let run) where run.id == readBack: return change(run, asked.act)
        case .maybe, .several: throw Changed()
        case .nothing(let run?): return outcome(timeLeft(run))
        case .nothing(nil):
            guard board.timers.runs.contains(where: { $0.phase(at: now()) != .finished }) else {
                return ThingOutcome(message: Copy.text("said.none"))
            }
            return ThingOutcome(message: Copy.text(asked.act == .resume ? "said.nonePaused" : "said.allPaused"))
        }
    }

    private func change(_ run: TimerRun, _ act: TimerRequest.Act) -> ThingOutcome {
        let isChanged = act == .pause ? board.pause(run.id) : board.resume(run.id)
        guard isChanged, let new = board.timers[run.id] else { return outcome(timeLeft(run)) }
        let reply = timeLeft(new)
        let ending = act == .pause ? " \(Copy.text("said.resume"))" : ""
        return outcome(.init(reply.text + ending, spoken: reply.spoken + ending, warning: warning)) { [board] in
            if act == .pause { board.resume(run.id) } else { board.pause(run.id) }
        }
    }

    private func outcome(_ reply: Conversation.Reply, undo: (@MainActor () -> Void)? = nil) -> ThingOutcome {
        ThingOutcome(message: reply.text, spoken: reply.spoken, undo: undo)
    }
}
