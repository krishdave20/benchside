import Foundation

/// What the runs under way have to say. One place elsewhere decides whether it is said.
@MainActor final class RunCues: SpokenUpdateSource {
    private let desk: ProtocolDesk
    private let timer: (TimerRun.ID) -> TimerRun?
    private let leads: () -> ReadyLeads
    private let now: () -> Date

    init(
        desk: ProtocolDesk, timer: @escaping (TimerRun.ID) -> TimerRun?,
        leads: @escaping () -> ReadyLeads = { .saved() }, now: @escaping () -> Date = { .now }
    ) {
        self.desk = desk
        self.timer = timer
        self.leads = leads
        self.now = now
    }

    convenience init(desk: ProtocolDesk, board: TimerBoard) {
        self.init(desk: desk, timer: { board.timers[$0] })
    }

    var spokenUpdates: [SpokenUpdate] {
        let date = now()
        let leads = leads()
        return desk.underWay.flatMap { item in
            let outlook = RunOutlook(item, timers: timer, at: date, leads: leads)
            return RunCueText(outlook: outlook, earlier: item.run.firstToDo.flatMap { desk.everyRun.note(on: $0.step.id, before: item.run) })
                .updates
        }
    }

    /// Before a run starts, or while it is under way: what to get out and get ready, one thing at a time.
    func beforeStart(_ id: UUID) -> [String] { desk[id].map { BeforeStart($0.run).spokenLines } ?? [] }
    func beforeStart(_ content: ProtocolContent) -> [String] {
        BeforeStart(materials: content.materials, steps: content.steps).spokenLines
    }
}

/// The lines for one run at one moment.
@MainActor struct RunCueText {
    /// How long before a timer ends to say what is next, for timers that are long enough for it.
    static let headsUp: TimeInterval = 120
    static let shortest: TimeInterval = 240
    /// After this, a line about a moment is old news.
    private static let fresh: TimeInterval = 600

    let outlook: RunOutlook
    let earlier: EarlierNote?
    private var run: ProtocolRun { outlook.item.run }

    var updates: [SpokenUpdate] {
        guard !run.isEnded else { return [] }
        guard let step = run.firstToDo else { return [howItWent].compactMap(\.self) }
        return [before, lastTime(step)].compactMap(\.self) + timer(step) + ready
    }

    /// The step after the one under way.
    private var next: ProtocolStep? { run.steps.filter { !$0.isSettled }.dropFirst().first?.step }

    // MARK: Lines, also shown on screen

    /// The next step's name, and its note if it has one.
    static func comingUp(_ step: ProtocolStep) -> String {
        let name = Copy.text("protocol.cue.soon", step.name.asSentence)
        return step.notes.isBlank ? name : "\(name) \(step.notes.trimmed)"
    }

    static func afterTimer(_ next: ProtocolStep?) -> String {
        next.map { Copy.text("protocol.run.upNext", $0.name) } ?? Copy.text("protocol.timer.last")
    }

    /// Word for word, with the day it was written.
    static func lastTime(_ note: EarlierNote) -> String {
        Copy.text(
            "protocol.cue.lastTime", note.at.formatted(.dateTime.day().month(.wide).year()), note.words.joined(separator: " "))
    }

    // MARK: Moments

    private var before: SpokenUpdate? {
        guard !run.steps.contains(where: \.isSettled) else { return nil }
        let lines = BeforeStart(run)
        let count = lines.materials.count + lines.ready.count
        let offer = count == 0 ? nil : ProtocolText().counted("protocol.cue.before", count)
        let words = ([offer] + lines.times.map(\.spoken)).compactMap(\.self).joined(separator: " ")
        return words.isEmpty ? nil : update("before", .step, at: run.startedAt, text: words)
    }

    private func lastTime(_ step: RunStep) -> SpokenUpdate? {
        earlier.map {
            var said = update("lastTime.\(step.id)", .step, at: run.stepOpenedAt, text: Self.lastTime($0))
            said.openText = Copy.text("protocol.cue.lastTime.open")
            return said
        }
    }

    private func timer(_ step: RunStep) -> [SpokenUpdate] {
        // Nothing while it is paused or between two waits: then the end isn't known.
        guard let timer = outlook.timer, timer.phase(at: outlook.date) == .running || timer.phase(at: outlook.date) == .finished,
            let ends = timer.estimatedFinish(at: outlook.date)
        else { return [] }
        let end = update("timerEnded.\(timer.id)", .step, at: ends, text: Self.afterTimer(next))
        guard let next, step.step.timedSeconds >= Self.shortest else { return [end] }
        let soon = SpokenUpdate(
            id: "run.\(run.id).soon.\(timer.id)", topic: .step, due: ends.addingTimeInterval(-Self.headsUp), expires: ends,
            text: Self.comingUp(next))
        return [soon, end]
    }

    private var ready: [SpokenUpdate] {
        outlook.ready.compactMap { ready in
            guard let due = ready.due else { return nil }
            return SpokenUpdate(
                id: "run.\(run.id).ready.\(ready.id)", topic: .reminder, due: due,
                // Of use until the step comes, whenever that is.
                expires: ready.needed.map { max($0, due) } ?? .distantFuture,
                text: ReadyText().line(ready.ahead.preparation, ready.ahead.step, number: ready.number, spoken: true))
        }
    }

    /// Asked once, and not if they already wrote something.
    private var howItWent: SpokenUpdate? {
        guard !run.hasNoteOnRun else { return nil }
        return update("wentHow", .step, at: run.stepOpenedAt, text: Copy.text("protocol.cue.went"))
    }

    private func update(_ name: String, _ topic: SpokenUpdate.Topic, at due: Date, text: String) -> SpokenUpdate {
        SpokenUpdate(id: "run.\(run.id).\(name)", topic: topic, due: due, expires: due.addingTimeInterval(Self.fresh), text: text)
    }
}
