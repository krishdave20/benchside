import Foundation
import Testing

@testable import Benchside

/// The day as somebody uses it: it fills itself in, takes a few words, and moves with what happens.
@MainActor @Suite struct DayFlowTests {
    private final class Clock { var now = Calendar.current.date(bySettingHour: 9, minute: 0, second: 0, of: ProtocolFixtures.start)! }
    private final class Lists {
        var toDos: [DaySources.ToDo] = []
        var done: [DaySources.ToDo] = []
        var meetings: [PlanMeeting] = []
        var reminders: [ReminderList.Alert] = []
        var thaws = ThawList()
        var pinned: [UUID] = []
    }
    private final class FakeTimers: TimerStarting, TimerLooking {
        var set = TimerSet()
        let clock: Clock
        init(_ clock: Clock) { self.clock = clock }
        func start(name: String?, program: TimerProgram) throws -> TimerRun.ID {
            let run = try TimerRun(name: name, program: program, start: clock.now)
            set.add(run)
            return run.id
        }
        func timer(_ id: TimerRun.ID) -> TimerRun? { set[id] }
    }

    private let clock: Clock
    private let lists = Lists()
    private let timers: FakeTimers
    private let library = ItemKeeper<SavedProtocol>(store: FakeItemStore<SavedProtocol>())
    private let desk: ProtocolDesk
    private let book: DayBook
    private let tea: UUID
    private let bread: UUID
    private let butter = Material(name: "Butter")

    init() throws {
        let clock = Clock()
        let timers = FakeTimers(clock)
        (self.clock, self.timers) = (clock, timers)
        let log = SessionLog(sessions: FakeItemStore<Session>(), notes: FakeItemStore<LogEntry>(), now: { clock.now })
        desk = ProtocolDesk(
            runs: FakeItemStore<FollowedRun>(), library: library, timers: timers, log: log, now: { clock.now }, startsTimers: { false })
        tea = try library.add(ProtocolContent(name: "Tea", steps: [ProtocolStep(name: "Pour")]))
        bread = try library.add(ProtocolContent(name: "Bread", materials: [butter], steps: [
            ProtocolStep(name: "Knead"), ProtocolStep(name: "Rise", timer: ProtocolFixtures.minutes(60)), ProtocolStep(name: "Slice"),
        ]))
        let defaults = try #require(UserDefaults(suiteName: "DayFlowTests.\(UUID())"))
        book = DayBook(library: library, desk: desk, board: timers, defaults: defaults, now: { clock.now })
        let lists = lists
        book.sources = DaySources(
            meetings: { lists.meetings }, toDos: { lists.toDos }, doneToDos: { lists.done },
            setDone: { id, isDone in
                if isDone, let toDo = lists.toDos.first(where: { $0.id == id }) {
                    lists.toDos.removeAll { $0.id == id }
                    lists.done.append(.init(id: id, words: toDo.words, doneAt: clock.now))
                } else if let toDo = lists.done.first(where: { $0.id == id }) {
                    lists.done.removeAll { $0.id == id }
                    lists.toDos.append(.init(id: id, words: toDo.words))
                }
            }, reminders: { _ in lists.reminders }, timers: { timers.set }, thaws: { lists.thaws }, pinned: { lists.pinned })
    }

    private func look() -> DayBook.Look { book.look(at: clock.now, leads: ReadyLeads()) }
    private func wait(_ minutes: Double) { clock.now += minutes * 60 }
    /// Minutes after nine.
    private func start(_ id: UUID) -> Int? { look().day.plan.blocks(of: id).first.map { Int(look().day.date($0.start).timeIntervalSince(nine) / 60) } }
    private var nine: Date { Calendar.current.date(bySettingHour: 9, minute: 0, second: 0, of: clock.now)! }
    private func at(_ hour: Int, _ minute: Int = 0) -> Date { Calendar.current.date(bySettingHour: hour, minute: minute, second: 0, of: clock.now)! }
    @discardableResult private func add(_ text: String) -> [DayBook.Added] { book.add(book.read(text).entries).added }

    // MARK: Opening it

    @Test func itOpensFilledInWithNothingSetUp() throws {
        lists.toDos = [.init(id: UUID(), words: "Order cups")]
        lists.meetings = [PlanMeeting(id: "m", title: "Tasting", start: at(11), end: at(12))]
        lists.reminders = [.init(reminder: UUID(), words: "Oven off", at: at(10), number: 1, count: 1)]
        _ = try timers.start(name: "Eggs", program: ProtocolFixtures.minutes(8))
        _ = try desk.start(#require(library[bread]))
        let kinds = look().lines.map { line in
            switch line.kind {
            case .work: "work"; case .wait: "wait"; case .task: "task"; case .meeting: "meeting"; case .lunch: "lunch"
            case .reminder: "reminder"; case .timer: "timer"; default: "other"
            }
        }
        #expect(Set(kinds) == ["work", "wait", "task", "meeting", "lunch", "reminder", "timer"])
        #expect(book.plan.items.isEmpty && book.plan.tasks == nil, "Looking adds nothing to what they asked for.")
    }

    @Test func anEmptyDayIsEmptyAndSaysSo() {
        #expect(look().lines.map(\.kind) == [.lunch])
        #expect(DayTalk(book: book).nextLine(at: clock.now) == nil)
    }

    @Test func likelyOnesAreOfferedAndNeverAdded() throws {
        lists.pinned = [bread]
        clock.now -= 7 * 86400
        let run = try #require(try book.start(tea))
        try desk.finish(run)
        clock.now += 7 * 86400
        #expect(book.likely.map(\.id) == [tea, bread])
        #expect(book.rows.isEmpty)
        add("tea")
        #expect(book.likely.map(\.id) == [bread])
    }

    @Test func manyToDosNeitherFillTheDayNorCountAsLeftOver() {
        lists.toDos = (0..<9).map { .init(id: UUID(), words: "Thing \($0)") }
        book.change { $0.leave = 10 * 60; $0.lunch = nil }
        #expect(look().day.tasks.filter { $0.placed != nil }.count == 4)
        #expect(look().day.left.isEmpty && look().toDosLeft == 5)
    }

    // MARK: Adding

    @Test func linesBecomeProtocolsAndTasks() throws {
        let added = add("bread at 10\nemail Sam 20 min\ntea after bread")
        try #require(added.count == 3)
        #expect(added[0].id == bread && added[2].id == tea)
        #expect(start(bread) == 60)
        #expect(look().day.tasks.map(\.words) == ["email Sam"] && look().day.tasks.first?.seconds == 1200)
        #expect(start(added[1].id) == 0)
        #expect(start(tea) == 60 + 5 + 60 + 5)
        // Lunch is at twelve, and nothing here reaches it.
        #expect(look().day.left.isEmpty)
    }

    @Test func theWordsOfAnOpenToDoAreThatToDo() {
        let toDo = UUID()
        lists.toDos = [.init(id: toDo, words: "Order cups")]
        #expect(add("order cups 10 min").map(\.id) == [toDo])
        #expect(look().day.tasks.count == 1 && look().day.tasks.first?.isExtra == false && look().day.tasks.first?.seconds == 600)
    }

    @Test func undoTakesBackEverythingThatWasAdded() {
        let old = book.plan
        book.add(book.read("bread\nemail Sam").entries).undo()
        #expect(book.plan == old)
    }

    @Test func aWrongGuessIsPutRight() throws {
        let id = try #require(add("bake").first).id
        add("tea after bake")
        _ = book.move(id) { $0.notBefore = self.at(10) }
        book.makeProtocol(id, bread)
        #expect(start(bread) == 60 && look().day.tasks.isEmpty)
        #expect(book.plan.when(tea)?.after == bread)
        let task = book.makeTask(bread, words: "Bread")
        #expect(start(task) == 60 && book.plan.items.map(\.id) == [tea])
    }

    // MARK: Deciding

    @Test func aTaskGoesIntoTheWait() throws {
        let email = try #require(add("bread\nemail Sam 20 min").last).id
        #expect(start(email) == 5)
        #expect(look().lines.first { $0.kind == .task(email) }?.during == library[bread]?.content.steps[1].id)
    }

    @Test func whatDoesNotFitGetsOneFix() throws {
        book.change { $0.leave = 10 * 60; $0.lunch = nil }
        add("bread")
        let day = look().day
        #expect(day.left == [bread] && start(bread) == nil)
        #expect(book.fix(for: bread, in: day, at: clock.now) == .tomorrow)
        _ = book.putOff(bread)
        #expect(look().day.left.isEmpty && book.idsTomorrow == [bread])
        // Something that was only asked for too late can begin earlier.
        add("tea at 9:58")
        #expect(book.fix(for: tea, in: look().day, at: clock.now) == .start(at(9)))
    }

    @Test func aLateStartOfTheWholeDayCanBeMovedUp() {
        book.change { $0.leave = 10 * 60; $0.lunch = nil; $0.startsAt = self.at(9, 50) }
        add("email 30 min")
        let day = look().day
        #expect(day.left.count == 1)
        #expect(day.left.first.map { book.fix(for: $0, in: day, at: clock.now) } == .startNow)
    }

    // MARK: Moving

    @Test func laterGoesBehindTheNextThing() throws {
        let ids = add("one 10 min\ntwo 20 min\nthree 10 min").map(\.id)
        let undo = book.later(ids[0])
        #expect(ids.map(start) == [20, 0, 30])
        undo()
        #expect(ids.map(start) == [0, 10, 30])
        _ = book.later(ids[2])
        #expect(start(ids[2]) == 90, "With nothing after it, an hour later.")
    }

    @Test func aDraggedLineLandsWhereItWasDropped() throws {
        let ids = add("one 10 min\ntwo 20 min\nthree 10 min").map(\.id)
        _ = book.move(ids[2], below: nil, in: look().day)
        #expect(ids.map(start) == [10, 20, 0])
        let line = try #require(look().lines.first { $0.kind == .task(ids[0]) })
        _ = book.move(ids[2], below: line, in: look().day)
        #expect(ids.map(start) == [0, 20, 10])
    }

    @Test func whatWasPutOffIsThereTheNextMorning() {
        let ids = add("bread\nemail Sam").map(\.id)
        for id in ids { _ = book.putOff(id) }
        #expect(look().day.tasks.isEmpty && book.rows.isEmpty && book.namesTomorrow == ["Bread", "email Sam"])
        clock.now = clock.now.addingTimeInterval(86400)
        #expect(ids.map(start) == [0, 5] && book.idsTomorrow.isEmpty)
    }

    // MARK: Connected

    @Test func tickingATaskTicksTheToDo() {
        let toDo = UUID()
        lists.toDos = [.init(id: toDo, words: "Order cups")]
        let undo = book.setDone(toDo, true)
        #expect(lists.toDos.isEmpty && book.earlier(at: clock.now).map(\.words) == ["Order cups"])
        undo()
        #expect(lists.toDos.map(\.id) == [toDo])
        let email = add("email")[0].id
        _ = book.setDone(email, true)
        #expect(!look().day.tasks.contains { $0.id == email } && book.earlier(at: clock.now).map(\.id) == [email])
    }

    @Test func aWaitStartsItsTimerAndAFinishedRunMovesTheRest() throws {
        add("bread\ntea after bread")
        #expect(!book.startTimer(bread))
        let run = try #require(try book.start(bread))
        #expect(!book.startTimer(bread), "The step in hand is work.")
        try desk.next(run)
        #expect(book.startTimer(bread))
        #expect(!look().lines.contains { if case .timer = $0.kind { true } else { false } }, "It is in the line of its step.")
        #expect(start(tea) == 65)
        try desk.finish(run)
        #expect(start(tea) == 0)
        #expect(book.earlier(at: clock.now).map(\.words) == ["Bread"])
    }

    @Test func runningLateMovesTheRestAndSaysSo() throws {
        add("bread\ntea after bread")
        book.remember(look().day)
        // Nothing has begun, so this is a later start and no delay.
        wait(30)
        book.remember(look().day)
        #expect(look().late == nil)
        _ = try book.start(bread)
        book.remember(look().day)
        wait(20)
        #expect(look().late == 1200)
        #expect(DayTalk(book: book).whatIsNext().text.contains("Running about 20 min late"))
        book.acceptDelay()
        #expect(look().late == nil)
        // A change of mind is no delay either.
        book.remember(look().day)
        _ = book.later(tea)
        #expect(look().late == nil)
    }

    @Test func frozenThingsAreSaidTodayAndTheEveningBefore() {
        lists.thaws.isOn = true
        lists.thaws.toggle(butter, in: bread)
        add("bread")
        #expect(look().thaws == [bread: ["Butter"]] && look().lines.first?.kind == .thaw(bread))
        let undo = book.settleThaw(bread)
        #expect(look().thaws.isEmpty)
        undo()
        _ = book.putOff(bread)
        let line = look().lines.first { $0.kind == .thaw(bread) }
        #expect(line.map { look().day.date($0.start) } == at(19))
        #expect(look().name(bread) == "Bread")
    }

    @Test func midnightIsTheEndOfADayWithoutATimeToLeave() {
        clock.now = at(23, 50)
        add("bread\nemail 5 min")
        #expect(look().day.left == [bread])
        #expect(look().lines.count == 1)
        wait(20)
        #expect(look().day.left.isEmpty, "The next day has room.")
    }

    // MARK: In words

    @Test func whatIsNextInWords() throws {
        let talk = DayTalk(book: book)
        _ = try timers.start(name: "Eggs", program: ProtocolFixtures.minutes(8))
        #expect(talk.whatIsNext().text.hasPrefix("Next: Eggs"))
        #expect(talk.nextLine(at: clock.now) == nil, "The Bench shows timers already.")
        timers.set = TimerSet()
        #expect(talk.whatIsNext().text.hasPrefix("Nothing planned"))
        add("tea\nemail Sam at 10")
        let answer = talk.whatIsNext()
        #expect(answer.text.hasPrefix("Next: Tea, now.") && answer.text.contains("email Sam"))
        #expect(talk.nextLine(at: clock.now)?.contains("Tea") == true)
    }

    @Test func aLineOfWordsIsAddedAndSaidBack() {
        let talk = DayTalk(book: book)
        let answer = talk.add("email Sam 20 min")
        #expect(answer.text == "Added email Sam. Task, 20 min.")
        #expect(answer.spoken == "Added email Sam. Task, 20 minutes.")
        #expect(talk.add("tea at two").text.contains("Protocol, at"))
        #expect(talk.add(" ").text == "Say what to add to the plan.")
        #expect(look().day.tasks.count == 1 && book.rows.count == 1)
    }
}
