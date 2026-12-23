import Foundation

/// Does what was asked for with things the app already has: timers, and notes in the Notebook.
/// Voice, typing and touch all reach the same timers and the same notes.
@MainActor final class BenchHelper {
    private static let startedLines = 8

    private let board: TimerBoard
    private let log: SessionLog
    let week: (any WeekTalking)?
    private let now: () -> Date
    private let pickLine: () -> Int
    private let intents = IntentText()
    private let timers = TimerText()
    /// Takes back the timer or note that was just made.
    private(set) var takeBack: (@MainActor () -> Conversation.Reply)?

    init(
        board: TimerBoard, log: SessionLog, week: (any WeekTalking)? = nil, now: @escaping () -> Date = { .now },
        pickLine: @escaping () -> Int = { .random(in: 1...BenchHelper.startedLines) }
    ) {
        self.board = board
        self.log = log
        self.week = week
        self.now = now
        self.pickLine = pickLine
    }

    /// Nil if this is not something it can do. The app then says so.
    func carryOut(_ intent: Intent) -> Conversation.Reply? {
        takeBack = nil
        switch intent {
        case .startNamedTimer(let name, let duration?):
            guard let id = try? board.start(name: name, duration: duration) else { return nil }
            takeBack = { [self] in remove(id) }
            return started(name.map { timers.name($0) }, screen(duration), spoken(duration))
        case .startTimer(let program):
            guard let id = try? board.start(name: nil, program: program) else { return nil }
            takeBack = { [self] in remove(id) }
            return .init(intents.understood(intent), spoken: Copy.text("said.program"), warning: warning)
        case .remind(let reminder): return remind(reminder)
        case .timeLeft(let name): return about(name) { self.timeLeft($0) }
        case .stopTimer(let name): return about(name) { self.pause($0) }
        case .command(.pause): return about(nil) { self.pause($0) }
        case .command(.resume): return resume()
        case .note(let text):
            guard let id = log.writeNote(text) else { return nil }
            takesBack(note: id)
            return .init(Copy.text(log.isNotSaved ? "said.note.notSaved" : "said.note", text))
        case .jot(let kind, let text): return jot(kind, text)
        case .readQuestions: return readQuestions()
        case .lookUp(let question): return BundledBook.shared.map { BookTalk(book: $0).answer(question) }
        default: return nil
        }
    }

    func takesBack(note id: LogEntry.ID) {
        takeBack = { [log] in .init(Copy.text(log.remove(id) ? "kept.undone" : "kept.changed")) }
    }

    var savingWarning: String? { log.isNotSaved ? Copy.text("protocol.notice.notSaved") : nil }

    /// A reminder is a timer with the thing to do as its name, so it rings and shows like any other.
    /// Nil if it repeats, which timers can't do.
    private func remind(_ reminder: Reminder) -> Conversation.Reply? {
        guard let duration = reminder.duration(from: now()),
            let id = try? board.start(name: reminder.text, duration: duration)
        else { return nil }
        takeBack = { [self] in remove(id) }
        let place = Copy.text("said.reminder")
        let heard = "\(intents.understood(.remind(reminder)))."
        guard case .after = reminder.when else { return .init("\(heard) \(place)", warning: warning) }
        let time = Copy.text("understood.reminder.after", spoken(duration))
        let aloud = Copy.text("understood.remind", reminder.text + Copy.text("understood.join") + time)
        return .init("\(heard) \(place)", spoken: "\(aloud). \(place)", warning: warning)
    }

    private func remove(_ id: TimerRun.ID) -> Conversation.Reply {
        guard board.timers[id] != nil else { return .init(Copy.text("kept.changed")) }
        board.remove(id)
        return .init(Copy.text("kept.undone"))
    }

    private func started(_ name: String?, _ screen: String, _ spoken: String) -> Conversation.Reply {
        let line = Copy.text("said.timer.line.\(pickLine())")
        func words(_ time: String) -> String {
            let fact = name.map { Copy.text("said.timer.named", $0, time) } ?? Copy.text("said.timer", time)
            return "\(fact) \(line)"
        }
        return .init(words(screen), spoken: words(spoken), warning: warning)
    }

    /// A timer that cannot ring or was not saved must not sound as if all is well.
    private var warning: String? {
        board.notice.map(timers.notice) ?? board.storageNotice.map(timers.notice)
    }

    // MARK: Timers that are running

    /// With several to choose from it changes nothing and says how each one stands.
    private func about(_ name: String?, _ act: (TimerRun) -> Conversation.Reply) -> Conversation.Reply {
        switch board.timers.find(name, at: now()) {
        case .none: return .init(name.map { Copy.text("said.none.named", $0) } ?? Copy.text("said.none"))
        case .one(let id): return board.timers[id].map(act) ?? .init(Copy.text("said.none"))
        case .several(let ids):
            let each = ids.compactMap { board.timers[$0] }.map(timeLeft)
            return .init(
                ([Copy.text("said.several")] + each.map(\.text)).joined(separator: " "),
                spoken: ([Copy.text("said.several")] + each.map(\.spoken)).joined(separator: " "))
        }
    }

    private func timeLeft(_ run: TimerRun) -> Conversation.Reply {
        let name = timers.name(run.name)
        let phase = run.phase(at: now())
        if phase == .finished { return .init(Copy.text("said.finished", name)) }
        if phase == .holding { return .init(Copy.text("said.holding", name)) }
        guard let left = left(run) else { return .init(Copy.text("said.noEnd", name)) }
        let key = phase == .paused ? "said.left.paused" : "said.left"
        return .init(Copy.text(key, name, screen(left)), spoken: Copy.text(key, name, spoken(left)))
    }

    /// "Stop" pauses. Nothing is lost if it was misheard, and "resume" carries on.
    private func pause(_ run: TimerRun) -> Conversation.Reply {
        guard board.pause(run.id), let run = board.timers[run.id] else { return timeLeft(run) }
        let reply = timeLeft(run)
        let next = Copy.text("said.resume")
        return .init("\(reply.text) \(next)", spoken: "\(reply.spoken) \(next)", warning: warning)
    }

    private func resume() -> Conversation.Reply {
        let paused = board.timers.runs.filter { $0.phase(at: now()) == .paused }
        guard let run = paused.first else { return .init(Copy.text("said.nonePaused")) }
        guard paused.count == 1 else { return .init(Copy.text("said.severalPaused")) }
        guard board.resume(run.id), let run = board.timers[run.id] else { return timeLeft(run) }
        return timeLeft(run)
    }

    // MARK: Times

    private func left(_ run: TimerRun) -> TimeSpan? {
        // Rounded up, so it never says there is no time left while some is.
        run.estimatedFinish(at: now()).map { TimeSpan(max(1, $0.timeIntervalSince(now()).rounded(.up)), .seconds) }
    }

    private func screen(_ time: TimeSpan) -> String { intents.calculations.quantities.screen(.time(time), field: .elapsedTime) }
    private func spoken(_ time: TimeSpan) -> String { intents.calculations.quantities.spoken(.time(time), field: .elapsedTime) }
}
