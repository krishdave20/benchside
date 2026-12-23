import Foundation
import Lexicon
import Testing

@testable import Benchside

/// Reminders by voice, from the words to the list that touch fills.
@MainActor @Suite struct ReminderTalkTests {
    private final class Phone: ReminderAlerting {
        var allowed = AlertPermission.allowed
        var pending: [ReminderList.Alert] = []
        func permission() async -> AlertPermission { allowed }
        func askPermission() async -> AlertPermission { allowed }
        func replaceReminders(with alerts: [ReminderList.Alert]) async -> Int { pending = alerts; return 0 }
    }
    private final class Room {
        var now = Date.now
        var hasHeadphones = false
    }

    private let phone = Phone()
    private let room = Room()
    private let book: ReminderBook
    private let board: TimerBoard
    private let flow: VoiceFlow
    private let noon: Date

    init() throws {
        let room = room
        // Noon here, whatever the time zone of the machine is.
        noon = try #require(Calendar.current.date(from: DateComponents(year: 2026, month: 6, day: 10, hour: 12)))
        room.now = noon
        let defaults = try #require(UserDefaults(suiteName: "ReminderTalkTests.\(UUID())"))
        book = ReminderBook(alerts: phone, defaults: defaults, now: { room.now })
        let log = SessionLog(sessions: FakeItemStore<Session>(), notes: FakeItemStore<LogEntry>(), now: { room.now })
        let library = ItemKeeper<SavedProtocol>(store: FakeItemStore<SavedProtocol>())
        board = TimerBoard(alerts: FakeAlerts(), store: FakeTimerStore(), now: { room.now })
        let desk = ProtocolDesk(runs: FakeItemStore<FollowedRun>(), library: library, timers: board, log: log, now: { room.now })
        let guide = StepGuide(desk: desk, library: library, board: board, now: { room.now })
        let reminders = ReminderHandler(book: book, isPrivate: { room.hasHeadphones }, now: { room.now })
        guide.reminders = reminders
        let waits = FakeClock()
        flow = VoiceFlow(
            parser: IntentParser(lexicon: try LabLexicon.bundled()), listener: FakeListener(), speaker: FakeSpeaker(), phrases: [],
            wait: { await waits.wait($0) })
        flow.guide = guide
        flow.things = ThingDesk([reminders, guide])
        let helper = BenchHelper(board: board, log: log, now: { room.now }, pickLine: { 1 })
        flow.carryOut = { helper.carryOut($0) }
        flow.takeBackLast = { helper.takeBack }
    }

    private func type(_ text: String) async {
        flow.submit(typed: text)
        await settle()
    }

    private func date(_ day: Int, _ hour: Int, _ minute: Int = 0) -> Date? {
        Calendar.current.date(from: DateComponents(year: 2026, month: 6, day: day, hour: hour, minute: minute))
    }

    private var readBack: String? { if case .thing(.confirm(let proposal)) = flow.conversation.phase { proposal.readBack } else { nil } }
    private var question: String? { if case .thing(.ask(let question)) = flow.conversation.phase { question.text } else { nil } }
    private var reply: Conversation.Reply? { if case .done(let reply) = flow.conversation.phase { reply } else { nil } }

    // MARK: Once

    @Test func aClockTimeIsReadBackAndKeptAfterAYes() async throws {
        await type("remind me to take the plates out tomorrow at 9 am")
        let line = try #require(readBack), nine = try #require(date(11, 9))
        #expect(line.contains("take the plates out") && line.contains("tomorrow, \(nine.formatted(.dateTime.weekday(.wide)))"))
        #expect(line.contains(ReminderTalk().clock(nine)))
        #expect(book.list.items.isEmpty, "Nothing before the yes.")
        await type("yes")
        #expect(book.list.items.map(\.words) == ["take the plates out"] && book.list.items.map(\.at) == [nine])
        #expect(phone.pending.map(\.at) == [nine] && board.timers.runs.isEmpty)
    }

    @Test(arguments: ["no", "cancel", "okay"])
    func anythingButAYesKeepsNothing(answer: String) async {
        await type("remind me to take the plates out tomorrow at 9 am")
        await type(answer)
        #expect(book.list.items.isEmpty)
    }

    /// Saying it twice is not a yes.
    @Test func theSameWordsAgainAreNotAYes() async {
        await type("remind me to take the plates out tomorrow at 9 am")
        await type("remind me to take the plates out tomorrow at 9 am")
        #expect(readBack != nil && book.list.items.isEmpty)
    }

    @Test func nineAloneIsAskedAbout() async {
        await type("remind me to take the plates out at nine")
        #expect(flow.conversation.phase == .notice(.sayAgain([.ambiguousTime])))
        await type("yes")
        #expect(book.list.items.isEmpty)
    }

    @Test(arguments: ["remind me to take the plates out at 9 am", "remind me to take the plates out at 9 am today"])
    func aTimeThatIsOverIsOfferedForTomorrow(phrase: String) async throws {
        await type(phrase)
        let nine = try #require(date(11, 9))
        #expect(try #require(readBack).hasPrefix(Copy.text("remind.said.over", ReminderTalk().clock(nine))))
        #expect(book.list.items.isEmpty)
        await type("yes")
        #expect(book.list.items.map(\.at) == [nine])
    }

    @Test func aTimeLaterTodayIsToday() async throws {
        await type("remind me to spin down at 15:30")
        let time = try #require(date(10, 15, 30))
        #expect(try #require(readBack).contains(Copy.text("remind.said.today", ReminderTalk().clock(time))))
        await type("yes")
        #expect(book.list.items.map(\.at) == [time])
    }

    @Test func aTimeThatPassesBeforeTheYesIsNotKept() async throws {
        await type("remind me to spin down at 15:30")
        room.now = try #require(date(10, 15, 31))
        await type("yes")
        #expect(book.list.items.isEmpty && reply?.text == Copy.text("kept.changed"))
    }

    /// It has a question for the PI in it, but it also has a time, so it has to ring.
    @Test func askingThePIAtATimeIsAReminder() async throws {
        await type("remind me to ask my PI about the gel at 3 pm")
        let three = try #require(date(10, 15))
        #expect(try #require(readBack).contains("ask my PI about the gel") && book.list.items.isEmpty)
        await type("yes")
        #expect(book.list.items.map(\.words) == ["ask my PI about the gel"] && book.list.items.map(\.at) == [three])
        #expect(phone.pending.map(\.at) == [three])
        await type("no, three")
        #expect(book.list.items.map(\.at) == [three])
    }

    @Test func inTwentyMinutesIsStillATimer() async {
        await type("remind me to check the gel in twenty minutes")
        #expect(board.timers.runs.map(\.name) == ["check the gel"] && book.list.items.isEmpty)
    }

    // MARK: A time course

    @Test func aTimeCourseSaysItsFirstAndLast() async throws {
        await type("remind me to take an OD every thirty minutes six times")
        let (first, last) = (try #require(date(10, 12, 30)), try #require(date(10, 15)))
        let line = try #require(readBack)
        #expect(line.contains("6") && line.contains(ReminderTalk().clock(first)) && line.contains(ReminderTalk().clock(last)))
        await type("yes")
        let item = try #require(book.list.items.first)
        #expect(item.words == "take an OD" && item.gap == 1800 && item.times == 6 && item.at == first && item.last == last)
        #expect(phone.pending.count == 6)
    }

    @Test(arguments: ["six", "six times", "6"])
    func withoutANumberItAsksHowMany(answer: String) async {
        await type("remind me to take an OD every thirty minutes")
        #expect(question == Copy.text("remind.said.howMany") && book.list.items.isEmpty)
        await type(answer)
        #expect(readBack != nil && book.list.items.isEmpty)
        await type("yes")
        #expect(book.list.items.map(\.times) == [6])
    }

    @Test func aNumberItCannotKeepIsAskedAgain() async {
        await type("remind me to take an OD every thirty minutes a hundred times")
        #expect(question == Copy.text("remind.said.range"))
        await type("remind me to take an OD every minute five times")
        #expect(reply?.text == Copy.text("remind.said.gap") && book.list.items.isEmpty)
    }

    // MARK: Afterwards

    @Test func scratchThatTakesItBack() async {
        await type("remind me to take the plates out tomorrow at 9 am")
        await type("yes")
        await type("scratch that")
        #expect(book.list.items.isEmpty && phone.pending.isEmpty && reply?.text == Copy.text("kept.undone"))
    }

    @Test func withoutNotificationsItSaysSo() async {
        phone.allowed = .denied
        await book.schedule()
        await type("remind me to take the plates out tomorrow at 9 am")
        await type("yes")
        #expect(book.list.items.count == 1 && reply?.text.contains(Copy.text("remind.said.off")) == true)
        await type("what are my reminders")
        #expect(reply?.spoken.contains(Copy.text("remind.off")) == true)
    }

    // MARK: Reading them

    @Test(arguments: ["what are my reminders", "What reminders do I have?", "read my reminders", "show me my reminders"])
    func theyAreReadOnlyWithHeadphones(phrase: String) async throws {
        await book.schedule()
        for (words, hours) in [("Tea", 1.0), ("Milk", 2), ("Bread", 3), ("Jam", 4)] {
            await book.save(PlannedReminder(words: words, at: noon.addingTimeInterval(hours * 3600)))
        }
        await type(phrase)
        let open = try #require(reply)
        #expect(open.text.contains("Tea") && open.text.contains("Jam"))
        #expect(open.spoken.contains("4") && !["Tea", "Milk", "Bread", "Jam"].contains(where: open.spoken.contains))
        room.hasHeadphones = true
        await type(phrase)
        let own = try #require(reply)
        #expect(own.spoken.contains("Tea") && own.spoken.contains("Bread") && !own.spoken.contains("Jam"))
    }

    @Test func withNoneItSaysSo() async {
        await book.schedule()
        await type("what are my reminders")
        #expect(reply?.text == Copy.text("remind.said.none"))
    }
}
