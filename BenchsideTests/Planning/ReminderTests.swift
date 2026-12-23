import Foundation
import Testing

@testable import Benchside

@Suite struct ReminderListTests {
    private let start = Date(timeIntervalSinceReferenceDate: 800_000_000)
    private func at(_ minutes: Double) -> Date { start.addingTimeInterval(minutes * 60) }

    @Test func aTimeCourseKeepsItsGap() {
        let course = PlannedReminder(words: "Stir", at: at(30), gap: 30 * 60, times: 6)
        #expect(course.moments == [30, 60, 90, 120, 150, 180].map(at))
        #expect(course.next(after: at(60)) == at(90) && course.next(after: at(180)) == nil && course.last == at(180))
        #expect(PlannedReminder(words: "Stir", at: at(5)).moments == [at(5)])
    }

    @Test func aDamagedOneCannotRunAway() {
        #expect(PlannedReminder(words: "a", at: start, gap: 0, times: 1_000_000).moments.count == 24)
        #expect(PlannedReminder(words: "a", at: start, gap: -5, times: -5).moments == [at(0), at(5)])
        #expect(PlannedReminder(words: "a", at: start, gap: .max, times: 24).last < .distantFuture)
    }

    @Test func alertsComeInOrderAndSayWhichOne() {
        var list = ReminderList()
        list.put(PlannedReminder(words: "Stir", at: at(10), gap: 10 * 60, times: 3))
        list.put(PlannedReminder(words: "Taste", at: at(25)))
        let alerts = list.alerts(after: at(10))
        #expect(alerts.map(\.words) == ["Stir", "Taste", "Stir"])
        #expect(alerts.map(\.number) == [2, 1, 3] && alerts.map(\.count) == [3, 1, 3])
    }

    @Test func blankWordsAddNothingAndUndoKeepsOne() throws {
        var list = ReminderList()
        let added = list.put(PlannedReminder(words: "  ", at: start))
        #expect(!added && list.items.isEmpty)
        let tea = PlannedReminder(words: " Tea ", at: start)
        list.put(tea)
        let taken = list.remove(tea.id)
        let removed = try #require(taken)
        #expect(removed.words == "Tea")
        list.put(removed)
        list.put(removed)
        #expect(list.items.count == 1)
    }

    @Test func oneThatIsOverStaysForADay() {
        var list = ReminderList()
        list.put(PlannedReminder(words: "Tea", at: start))
        list.put(PlannedReminder(words: "Milk", at: at(60)))
        #expect(list.inOrder(at: at(1)).map(\.words) == ["Milk", "Tea"])
        list.dropOld(at: at(24 * 60))
        #expect(list.items.count == 2)
        list.dropOld(at: at(24 * 60 + 1))
        #expect(list.items.map(\.words) == ["Milk"])
    }

    @Test func tomorrowAtNineIsByTheClock() throws {
        var calendar = Calendar(identifier: .gregorian)
        calendar.timeZone = try #require(TimeZone(identifier: "America/Chicago"))
        // Clocks go forward on 8 March 2026, so nine is 14 hours after six in the evening, not 15.
        let evening = try #require(calendar.date(from: DateComponents(year: 2026, month: 3, day: 7, hour: 18)))
        let nine = PlannedReminder.tomorrowAtNine(from: evening, calendar: calendar).at
        #expect(calendar.component(.hour, from: nine) == 9 && nine.timeIntervalSince(evening) == 14 * 3600)
    }

    /// iOS refuses past 64, and then a timer could end in silence.
    @Test func timersKeepRoomForTheMostSamples() {
        let samples = Stagger.sampleRange.upperBound * 2
        #expect(AlertPlan.systemLimit - ReminderList.mostAlerts - 1 >= samples)
    }

    @Test func theWordsSayWhereItIs() {
        let text = ReminderText()
        let course = PlannedReminder(words: "Stir", at: at(10), gap: 90 * 60, times: 3)
        let lines = text.lines(course, at: at(11))
        #expect(lines.count == 2 && lines[0].contains("2") && lines[0].contains("3") && lines[1].contains("1 h 30 min"))
        #expect(text.lines(PlannedReminder(words: "Tea", at: at(0)), at: at(1)).count == 1)
    }
}

@MainActor @Suite struct ReminderBookTests {
    private final class FakeAlerts: ReminderAlerting {
        var allowed = AlertPermission.notAsked
        var answer = AlertPermission.allowed
        var refuses = 0
        var asked = 0
        var pending: [ReminderList.Alert] = []
        func permission() async -> AlertPermission { allowed }
        func askPermission() async -> AlertPermission { asked += 1; allowed = answer; return answer }
        func replaceReminders(with alerts: [ReminderList.Alert]) async -> Int {
            await Task.yield()
            pending = alerts
            return refuses
        }
    }
    private final class Clock { var now = Date(timeIntervalSinceReferenceDate: 800_000_000) }

    private let alerts = FakeAlerts()
    private let clock = Clock()
    private let defaults: UserDefaults

    init() throws { defaults = try #require(UserDefaults(suiteName: "ReminderBookTests.\(UUID())")) }

    private func book() -> ReminderBook { ReminderBook(alerts: alerts, defaults: defaults, now: { [clock] in clock.now }) }
    private func reminder(_ words: String, _ minutes: Double, gap: Int? = nil, times: Int? = nil) -> PlannedReminder {
        PlannedReminder(words: words, at: clock.now.addingTimeInterval(minutes * 60), gap: gap, times: times)
    }

    @Test func itAsksOnlyWhenOneIsSaved() async {
        let book = book()
        await book.schedule()
        #expect(alerts.asked == 0 && book.next == nil)
        #expect(await book.save(reminder("Tea", 10)))
        #expect(alerts.asked == 1 && alerts.pending.map(\.words) == ["Tea"] && book.notice == nil)
        #expect(self.book().list == book.list)
    }

    @Test func oneThatIsOverOrBlankIsNotSaved() async {
        let book = book()
        #expect(await book.save(reminder("Tea", -1)) == false)
        #expect(await book.save(reminder(" ", 1)) == false)
        #expect(book.list.items.isEmpty && alerts.asked == 0)
        // The first is over, and the rest is not.
        #expect(await book.save(reminder("Stir", -1, gap: 600, times: 3)))
        #expect(alerts.pending.map(\.number) == [2, 3])
    }

    @Test func moreThanFitAreSetLater() async {
        let book = book()
        await book.save(reminder("Stir", 10, gap: 600, times: 20))
        #expect(alerts.pending.count == 15 && book.notice == .later(5))
        clock.now += 6 * 600 + 1
        await book.schedule()
        #expect(alerts.pending.map(\.number) == Array(7...20) && book.notice == nil)
    }

    @Test func deletingAndUndoReachTheAlerts() async throws {
        let book = book()
        let tea = reminder("Tea", 10)
        await book.save(tea)
        let removed = try #require(book.remove(tea.id))
        await book.schedule()
        #expect(alerts.pending.isEmpty)
        book.restore(removed)
        await book.schedule()
        #expect(alerts.pending.map(\.words) == ["Tea"])
    }

    @Test func aProblemIsSaid() async {
        alerts.answer = .denied
        let book = book()
        await book.save(reminder("Tea", 10))
        #expect(book.notice == .notificationsOff && book.list.items.count == 1)
        alerts.allowed = .allowed
        alerts.refuses = 1
        await book.schedule()
        #expect(book.notice == .refused)
        alerts.allowed = .notAsked
        await self.book().schedule()
        #expect(alerts.asked == 1, "A restored list never asks by itself.")
    }

    /// They would come if notifications were turned on again while the app is closed.
    @Test(arguments: [AlertPermission.denied, .notAsked])
    func withNotificationsOffNothingIsLeftWaiting(permission: AlertPermission) async {
        let book = book()
        let tea = reminder("Tea", 10)
        await book.save(tea)
        await book.save(reminder("Milk", 20))
        alerts.allowed = permission
        book.remove(tea.id)
        await book.schedule()
        #expect(alerts.pending.isEmpty && book.notice != nil)
        alerts.allowed = .allowed
        await book.schedule()
        #expect(alerts.pending.map(\.words) == ["Milk"] && book.notice == nil)
    }

    @Test func theLatestListLandsLast() async {
        let book = book()
        async let one = book.save(reminder("One", 10))
        async let two = book.save(reminder("Two", 20))
        _ = await (one, two)
        #expect(alerts.pending.map(\.words) == ["One", "Two"])
    }
}
