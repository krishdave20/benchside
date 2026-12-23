import Foundation

/// Does what was asked for with things the app already has: timers, and notes in the Notebook.
/// Voice, typing and touch all reach the same timers and the same notes.
@MainActor final class BenchHelper {
    private static let startedLines = 8

    let board: TimerBoard
    private let log: SessionLog
    let week: (any WeekTalking)?
    /// Today's plan. Set once it is there, because the plan needs the timers too.
    var day: DayTalk?
    /// Shows one of the tabs. Nil in tests.
    var open: ((Page) -> Void)?
    let now: () -> Date
    private let pickLine: () -> Int
    private let intents = IntentText()
    let timers = TimerText()
    /// The timer a doubtful name was read back as. The yes is for that one.
    var readBack: TimerRun.ID?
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
        case .note(let text):
            guard let id = log.writeNote(text) else { return nil }
            takesBack(note: id)
            var reply = Conversation.Reply(Copy.text(log.isNotSaved ? "said.note.notSaved" : "said.note", text))
            if !log.isNotSaved { reply.ways = Copy.ways("said.note", text) }
            return reply
        case .jot(let kind, let text): return jot(kind, text)
        case .startTimers(let times): return start(times)
        case .open(let page):
            guard let open else { return nil }
            open(page)
            return .init(Copy.text("tab.\(page.rawValue)"))
        // With no protocol under way, "what's next" is about the day.
        case .day(nil), .command(.whatsNext), .command(.readStep): return day.map { reply(to: $0.whatIsNext()) }
        case .day(let words?):
            guard let (answer, undo) = day?.adding(words) else { return nil }
            if let undo { takeBack = { undo(); return .init(Copy.text("kept.undone")) } }
            return reply(to: answer)
        case .readQuestions: return readQuestions()
        case .lookUp(let question): return BundledBook.shared.map { BookTalk(book: $0).answer(question) }
        default: return nil
        }
    }

    private func reply(to answer: DayAnswer) -> Conversation.Reply { .init(answer.text, spoken: answer.spoken) }

    private func start(_ times: [NamedTime]) -> Conversation.Reply? {
        let ids = times.compactMap { try? board.start(name: $0.name, duration: $0.duration) }
        guard !ids.isEmpty else { return nil }
        takeBack = { [self] in
            ids.forEach { board.remove($0) }
            return .init(Copy.text("kept.undone"))
        }
        func words(_ time: (TimeSpan) -> String) -> String {
            times.prefix(ids.count).map { Copy.text("said.timer.named", timers.name($0.name), time($0.duration)) }.joined(separator: " ")
        }
        return .init(words(screen), spoken: words(spoken), warning: warning)
    }

    func takesBack(note id: LogEntry.ID) {
        takeBack = { [log] in .init(Copy.text(log.remove(id) ? "kept.undone" : "kept.changed")) }
    }

    var savingWarning: String? { log.isNotSaved ? Copy.text("protocol.notice.notSaved") : nil }

    /// "In twenty minutes" is a timer with the thing to do as its name, so it rings and shows like any
    /// other. A clock time and a time course go to `ReminderHandler`, which reads them back first.
    private func remind(_ reminder: Reminder) -> Conversation.Reply? {
        guard case .after(let duration) = reminder.when, let id = try? board.start(name: reminder.text, duration: duration)
        else { return nil }
        takeBack = { [self] in remove(id) }
        let place = Copy.text("said.reminder")
        let heard = "\(intents.understood(.remind(reminder)))."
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
        var reply = Conversation.Reply(words(screen), spoken: words(spoken), warning: warning)
        if warning == nil {
            let ways = name.map { Copy.ways("said.timer.named", $0, spoken) } ?? Copy.ways("said.timer", spoken)
            reply.ways = [reply.spoken] + ways.dropFirst()
        }
        return reply
    }

    /// A timer that cannot ring or was not saved must not sound as if all is well.
    var warning: String? {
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

    func timeLeft(_ run: TimerRun) -> Conversation.Reply {
        let name = timers.name(run.name)
        let phase = run.phase(at: now())
        if phase == .finished { return .init(Copy.text("said.finished", name)) }
        if phase == .holding { return .init(Copy.text("said.holding", name)) }
        guard let left = left(run) else { return .init(Copy.text("said.noEnd", name)) }
        let key = phase == .paused ? "said.left.paused" : "said.left"
        var reply = Conversation.Reply(Copy.text(key, name, screen(left)), spoken: Copy.text(key, name, spoken(left)))
        reply.ways = Copy.ways(key, name, spoken(left))
        return reply
    }

    // MARK: Times

    func left(_ run: TimerRun) -> TimeSpan? {
        // Rounded up, so it never says there is no time left while some is.
        run.estimatedFinish(at: now()).map { TimeSpan(max(1, $0.timeIntervalSince(now()).rounded(.up)), .seconds) }
    }

    func screen(_ time: TimeSpan) -> String { intents.calculations.quantities.screen(.time(time), field: .elapsedTime) }
    func spoken(_ time: TimeSpan) -> String { intents.calculations.quantities.spoken(.time(time), field: .elapsedTime) }
}
