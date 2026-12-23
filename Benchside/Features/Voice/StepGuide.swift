import Foundation
import Observation

/// Stepping through a protocol by voice. It calls the same functions on the desk as the buttons,
/// so the step on screen changes with it.
///
/// Nothing in here words a step. Names, notes and numbers are said as they were saved.
@MainActor @Observable final class StepGuide {
    enum Result {
        /// `undo` takes it back, for "scratch that". Nil if nothing changed or it cannot be undone.
        case said(Conversation.Reply, undo: (@MainActor () -> Conversation.Reply)? = nil)
        /// It cannot be taken back, or it is doubtful, so it needs a yes first.
        case ask(RunCommand)
        /// Has to be planned and read back first, such as a reminder. With runs under way and none on
        /// screen, this opens one or asks which.
        case open(ThingRequest)
        /// Goes through the ordinary calculation, which asks for what is missing.
        case work(CalculationRequest)
    }

    /// Reads back a reminder with a clock time, or one that repeats.
    var reminders: ReminderHandler?
    /// A plate or a master mix, which "next" and "back" are about too.
    var filling: FillHandler?
    /// The run to open, for `RootView`.
    var opening: UUID?
    /// The run in front of the person.
    private(set) var onScreen: UUID?
    /// The calculator to open over the step, for `StepHelpRow`.
    var calculating: StepCalculation?

    let desk: ProtocolDesk
    let library: ItemKeeper<SavedProtocol>
    private let board: TimerBoard
    let now: () -> Date
    let words = StepWords()

    init(desk: ProtocolDesk, library: ItemKeeper<SavedProtocol>, board: TimerBoard, now: @escaping () -> Date = { .now }) {
        self.desk = desk
        self.library = library
        self.board = board
        self.now = now
    }

    func appear(_ id: UUID) {
        onScreen = id
        filling?.forgetPick()
    }
    func disappear(_ id: UUID) { if onScreen == id { onScreen = nil } }

    var shown: FollowedRun? { onScreen.flatMap { desk[$0] }.flatMap { $0.run.isEnded ? nil : $0 } }

    /// Nil if this has nothing to do with protocols. `isAgreed` means a yes was already given.
    func carryOut(_ intent: Intent, isAgreed: Bool) -> Result? {
        switch intent {
        case .note(let text): return shown.flatMap { note(text, in: $0) }
        case .startTimer(let program):
            guard let shown, let step = shown.run.current?.step, StepHelps.of(step).offers.contains(program) else { return nil }
            return startTimer(shown, program)
        case .startNamedTimer(let name, let time?): return shown.flatMap { startTimer(time, named: name, in: $0) }
        case .remind(let reminder): return reminders?.request(for: reminder).map { .open($0) }
        case .command(let command):
            guard Self.commands.contains(command) else { return nil }
            if let shown { return carryOut(command, in: shown, isAgreed: isAgreed) }
            // What is on screen wins. With neither in front and both under way, this asks which.
            if onScreen == nil, FillHandler.commands.contains(command), let filling, let target = filling.target {
                return desk.underWay.isEmpty || filling.isSettled(target)
                    ? filling.carryOut(command, on: target) : .open(FillWords.which)
            }
            // Without a run these two mean something else.
            if command == .stepTimer || command == .repeatStep { return nil }
            guard !desk.underWay.isEmpty else { return .said(.init(Copy.text("steps.none"))) }
            return .open(ThingRequest(action: .open, kind: .savedProtocol))
        default: return nil
        }
    }

    /// "Undo" with nothing of the voice's own to take back, as after a tap.
    func undo() -> Result? { shown?.run.lastMarked == nil ? nil : .ask(.reopen) }

    private static let commands: Set<RunCommand> = [
        .next, .back, .skip, .redo, .reopen, .repeatStep, .readStep, .stepTime, .stepTimer, .whereWasI, .whatsNext,
        .holdPlace, .finishRun, .workOut,
    ]

    private func carryOut(_ command: RunCommand, in item: FollowedRun, isAgreed: Bool) -> Result? {
        let run = item.run
        switch command {
        case .next, .skip: return forward(item, skips: command == .skip)
        case .back:
            guard (try? desk.back(item.id)) != nil else { return .said(.init(Copy.text("steps.first"))) }
            return .said(arrived(item.id))
        case .redo:
            guard run.current != nil else { return .said(words.end) }
            guard isAgreed else { return .ask(.redo) }
            return (try? desk.redo(item.id)).map { .said(arrived(item.id)) }
        case .reopen:
            guard run.lastMarked != nil else { return .said(.init(Copy.text("steps.nothingMarked"))) }
            return .said(reopen(item.id))
        case .whereWasI: return .said(words.place(run))
        case .holdPlace: return .said(words.place(run, after: Copy.text("steps.held")))
        case .whatsNext: return .said(run.current == nil ? words.end : words.next(run.upNext?.step))
        case .readStep, .repeatStep: return .said(run.current.map { words.whole($0.step, in: run) } ?? words.end)
        case .stepTime:
            guard run.current != nil else { return .said(words.end) }
            return .said(StepAnswers(item).answer(.howLong(about: [])) ?? .init(Copy.text("steps.noTime")))
        case .stepTimer: return startTimer(item)
        case .workOut: return workOut(item)
        case .finishRun:
            guard isAgreed else { return .ask(.finishRun) }
            return (try? desk.finish(item.id)).map { .said(.init(Copy.text("steps.finished", item.name))) }
        default: return nil
        }
    }

    private func forward(_ item: FollowedRun, skips: Bool) -> Result {
        guard let step = item.run.current else { return .said(words.end) }
        if skips, step.isSettled { return .said(.init(Copy.text("steps.marked"))) }
        do {
            if skips { try desk.skip(item.id) } else { try desk.next(item.id) }
        } catch {
            return .said(.init(Copy.text("steps.failed")))
        }
        return .said(arrived(item.id)) { [self] in
            // After going back, "next" only moved on, so there is no mark to take away.
            if step.isSettled {
                try? desk.back(item.id)
                return arrived(item.id)
            }
            // A tap may have marked another step since.
            guard desk[item.id]?.run.lastMarked?.id == step.id else { return .init(Copy.text("kept.changed")) }
            return reopen(item.id)
        }
    }

    private func reopen(_ id: UUID) -> Conversation.Reply {
        guard (try? desk.reopenLast(id)) != nil, let run = desk[id]?.run else {
            return .init(Copy.text("steps.nothingMarked"))
        }
        return words.place(run, after: Copy.text("steps.reopened"))
    }

    /// Where things stand after a move. It offers the timer and never starts it. The desk may have, if
    /// the person wants timers to start with their step.
    func arrived(_ id: UUID) -> Conversation.Reply {
        guard let item = desk[id] else { return .init(Copy.text("kept.changed")) }
        guard let step = item.run.current else { return words.end }
        let most = highlight(step, in: item)
        var reply = words.place(item.run, ending: most?.screen, spokenEnding: most?.spoken)
        reply.offer = most?.offer
        return desk.isNotSaved ? .init(reply.text, spoken: reply.spoken, warning: Copy.text("protocol.notice.notSaved")) : reply
    }

    // MARK: Timer and notes

    func timer(of step: RunStep, in item: FollowedRun) -> TimerRun? {
        item.timers[step.id].flatMap { board.timers[$0] }
    }

    /// Nil if the step has no time, so that it is asked for.
    func startTimer(_ item: FollowedRun, _ found: TimerProgram? = nil) -> Result? {
        guard let step = item.run.current,
            let program = found ?? step.step.timer ?? StepHelps.of(step.step).onlyTime
        else { return nil }
        if step.isSettled { return .said(.init(Copy.text("steps.marked"))) }
        // Saying it twice must not start a second one.
        if let timer = timer(of: step, in: item), found == nil || timer.program == found {
            return .said(.init(Copy.text("steps.timer.already")))
        }
        guard (try? desk.startTimer(item.id, program)) != nil, desk[item.id]?.timers[step.id] != nil else {
            return .said(.init(Copy.text("later.timers")))
        }
        let time = words.protocols.timer(program)
        let warning = board.notice.map(TimerText().notice) ?? board.storageNotice.map(TimerText().notice)
        return .said(.init(
            Copy.text("steps.timer.started", time.screen), spoken: Copy.text("steps.timer.started", time.spoken),
            warning: warning))
    }

    private func note(_ text: String, in item: FollowedRun) -> Result? {
        guard (try? desk.note(item.id, text)) != nil else { return nil }
        return .said(.init(Copy.text(desk.isNotSaved ? "said.note.notSaved" : "said.note", text)))
    }
}

extension ProtocolRun {
    /// The step that `reopenLast` would open again. Settled steps always come first.
    var lastMarked: RunStep? {
        guard !isEnded, let last = steps.last(where: \.isSettled) else { return nil }
        if case .stopped = last.outcome { return nil }
        return last
    }
}
