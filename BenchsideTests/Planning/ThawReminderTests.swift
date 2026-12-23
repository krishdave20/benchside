import Foundation
import Testing

@testable import Benchside

@Suite struct ThawListTests {
    private let toast = UUID()
    private let butter = Material(name: "Butter")
    private let calendar: Calendar = {
        var calendar = Calendar(identifier: .gregorian)
        calendar.timeZone = TimeZone(identifier: "America/Chicago")!
        return calendar
    }()

    private func date(_ day: Int, _ hour: Int, month: Int = 6) -> Date {
        calendar.date(from: DateComponents(year: 2026, month: month, day: day, hour: hour))!
    }

    private func reminder(_ list: ThawList, _ materials: [Material], now: Date? = nil) -> ThawReminder? {
        list.reminder(for: [.init(id: toast, materials: materials)], on: date(10, 9), now: now ?? date(9, 12), calendar: calendar)
    }

    private func marked() -> ThawList {
        var list = ThawList()
        list.isOn = true
        list.toggle(butter, in: toast)
        return list
    }

    @Test func itIsOffAndEmptyAtFirst() {
        #expect(!ThawList().isOn && ThawList().items.isEmpty)
        var off = marked()
        off.isOn = false
        #expect(reminder(off, [butter]) == nil)
    }

    @Test func itComesTheEveningBefore() {
        #expect(reminder(marked(), [butter]) == .init(date: date(9, 19), things: ["Butter"]))
        #expect(reminder(marked(), [butter], now: date(9, 19)) == nil)
    }

    @Test func theClockChangeDoesNotMoveIt() {
        // Clocks go forward on 8 March 2026.
        #expect(marked().evening(before: date(9, 9, month: 3), calendar: calendar) == date(8, 19, month: 3))
        #expect(marked().evening(before: date(8, 9, month: 3), calendar: calendar) == date(7, 19, month: 3))
    }

    @Test func onlyWhatWasMarkedIsNamed() {
        var list = marked()
        #expect(reminder(list, [butter, Material(name: "Bread")])?.things == ["Butter"])
        list.add("  Berries ", to: toast)
        list.add(" ", to: toast)
        list.add("butter", to: toast)
        #expect(reminder(list, [butter])?.things == ["Butter", "Berries"])
        list.toggle(butter, in: toast)
        #expect(!list.isMarked(butter.id, in: toast))
    }

    @Test func aProtocolOutOfThePlanIsLeftOut() {
        var list = marked()
        list.add("Peas", to: UUID())
        #expect(reminder(list, [butter])?.things == ["Butter"])
    }

    @Test func aMaterialGoesByItsNameToday() {
        var renamed = butter
        renamed.name = "Salted butter"
        #expect(reminder(marked(), [renamed])?.things == ["Salted butter"])
        #expect(reminder(marked(), []) == nil)
    }

    @Test func undoBringsALineBackOnce() throws {
        var list = marked()
        let item = try #require(list.items.first)
        list.remove(item.id)
        list.restore(item)
        list.restore(item)
        #expect(list.items == [item])
    }
}

@MainActor @Suite struct ThawBookTests {
    private typealias F = ProtocolFixtures

    private final class FakeAlerts: ThawAlerting {
        var allowed = AlertPermission.notAsked
        var answer = AlertPermission.allowed
        var works = true
        var asked = 0
        var pending: ThawReminder?
        func permission() async -> AlertPermission { allowed }
        func askPermission() async -> AlertPermission { asked += 1; allowed = answer; return answer }
        func replace(with reminder: ThawReminder?) async -> Bool {
            pending = works ? reminder : nil
            return works || reminder == nil
        }
    }

    private struct NoTimers: Error {}
    private final class NoBoard: TimerStarting, TimerLooking {
        func start(name: String?, program: TimerProgram) throws -> TimerRun.ID { throw NoTimers() }
        func timer(_ id: TimerRun.ID) -> TimerRun? { nil }
    }

    private let alerts = FakeAlerts()
    private let library = ItemKeeper<SavedProtocol>(store: FakeItemStore<SavedProtocol>())
    private let defaults: UserDefaults
    private let book: DayBook
    private let board = NoBoard()
    private let butter = Material(name: "Butter")
    private let toast: UUID

    init() throws {
        defaults = try #require(UserDefaults(suiteName: "ThawBookTests.\(UUID())"))
        let log = SessionLog(sessions: FakeItemStore<Session>(), notes: FakeItemStore<LogEntry>(), now: { F.start })
        let desk = ProtocolDesk(runs: FakeItemStore<FollowedRun>(), library: library, timers: board, log: log, now: { F.start })
        book = DayBook(library: library, desk: desk, board: board, defaults: defaults, now: { F.start })
        toast = try library.add(ProtocolContent(name: "Toast", materials: [butter], steps: [ProtocolStep(name: "Brown")]))
        let toast = toast
        book.change { $0.toggle(toast); $0.startsAt = F.at(3 * 86_400) }
    }

    private func thaw() -> ThawBook { ThawBook(book: book, alerts: alerts, defaults: defaults, now: { F.start }) }

    @Test func nothingIsAskedUntilItIsTurnedOn() async {
        let thaw = thaw()
        thaw.change { $0.toggle(butter, in: toast) }
        await thaw.schedule()
        #expect(alerts.asked == 0 && alerts.pending == nil && thaw.notice == nil)
        await thaw.setOn(true)
        #expect(alerts.asked == 1 && alerts.pending?.things == ["Butter"])
        #expect(self.thaw().list == thaw.list)
        await thaw.setOn(false)
        #expect(alerts.pending == nil)
    }

    /// Turned on, on another phone, and then restored here.
    @Test func aRestoredReminderSaysThatThisPhoneNeverAsked() async {
        let old = thaw()
        old.change { $0.toggle(butter, in: toast); $0.isOn = true }
        let thaw = thaw()
        await thaw.schedule()
        #expect(thaw.notice == .notAsked && alerts.asked == 0 && alerts.pending == nil)
        await thaw.setOn(false)
        await thaw.setOn(true)
        #expect(thaw.notice == nil && alerts.pending?.things == ["Butter"])
    }

    @Test func leavingThePlanTakesItAway() async {
        let thaw = thaw()
        thaw.change { $0.toggle(butter, in: toast) }
        await thaw.setOn(true)
        library.remove(toast)
        #expect(thaw.reminder == nil)
        await thaw.schedule()
        #expect(alerts.pending == nil)
    }

    @Test func aNoOrARefusalIsSaid() async {
        let thaw = thaw()
        thaw.change { $0.toggle(butter, in: toast) }
        alerts.answer = .denied
        await thaw.setOn(true)
        #expect(thaw.notice == .notificationsOff && alerts.pending == nil)
        alerts.allowed = .allowed
        alerts.works = false
        await thaw.schedule()
        #expect(thaw.notice == .refused)
    }
}
