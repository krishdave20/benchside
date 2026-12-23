import Foundation

/// Reminders by voice. The voice code asks, reads back and waits for the yes, and `ReminderBook` keeps
/// them, the same list that touch fills.
@MainActor final class ReminderHandler: ThingHandler {
    let kinds: Set<ThingRequest.Kind> = []
    let names: [String] = []

    private let book: ReminderBook
    private let now: () -> Date
    /// False if other people may hear it.
    private let isPrivate: () -> Bool
    private let text = ReminderTalk()
    private var asked: Reminder?
    /// What was read back. The yes is for exactly these times.
    private var planned: PlannedReminder?

    struct TooLate: Error {}

    init(book: ReminderBook, isPrivate: @escaping () -> Bool, now: @escaping () -> Date = { .now }) {
        self.book = book
        self.isPrivate = isPrivate
        self.now = now
    }

    /// Nil for "in twenty minutes", which is a timer with a name.
    func request(for reminder: Reminder) -> ThingRequest? {
        // No kind, which no other request to make something is without.
        var request = ThingRequest(action: .make, name: reminder.text)
        switch reminder.when {
        case .at: break
        case .every(_, let times): request.details[.count] = times.map { .count($0) }
        case .after, nil: return nil
        }
        asked = reminder
        return request
    }

    func plan(_ request: ThingRequest) -> ThingPlan? {
        planned = nil
        if request == ReminderQuestion.request { return .ready(readBack: "", needsYes: false) }
        guard request.action == .make, request.kind == nil, let asked, asked.text == request.name else { return nil }
        // "No, today" changes a date that a bottle has and a reminder does not.
        guard request.details[.madeOn] == nil else { return .refused(Copy.text("remind.said.again")) }
        return switch asked.when {
        case .at(let clock, let day): plan(asked.text, clock, day)
        case .every(let gap, _): plan(asked.text, every: gap, request.details[.count])
        case .after, nil: nil
        }
    }

    private func plan(_ words: String, _ clock: ClockTime, _ day: Reminder.Day?) -> ThingPlan {
        func date(_ day: Reminder.Day) -> Date? {
            Reminder(text: words, when: .at(clock, day: day)).duration(from: now()).map { now().addingTimeInterval($0.value(in: .seconds)) }
        }
        let today = day == .tomorrow ? nil : date(.today)
        guard let at = today ?? date(.tomorrow) else { return .refused(Copy.text("remind.said.noTime")) }
        planned = PlannedReminder(words: words, at: at)
        let readBack = Copy.text("remind.said.at", text.when(at, from: now()), words)
        guard day != .tomorrow, today == nil else { return .ready(readBack: readBack, needsYes: true) }
        // It is over for today, so tomorrow is a question and not a guess.
        return .ready(readBack: "\(Copy.text("remind.said.over", text.clock(at))) \(readBack)", needsYes: true)
    }

    private func plan(_ words: String, every gap: TimeSpan, _ count: ThingRequest.Detail?) -> ThingPlan {
        let seconds = gap.value(in: .seconds).rounded()
        let range = PlannedReminder.gapRange
        guard seconds >= Double(range.lowerBound), seconds <= Double(range.upperBound) else {
            return .refused(Copy.text("remind.said.gap"))
        }
        guard case .count(let times)? = count else { return .missing(.count, question: Copy.text("remind.said.howMany")) }
        guard PlannedReminder.timesRange.contains(times) else { return .missing(.count, question: Copy.text("remind.said.range")) }
        let item = PlannedReminder(words: words, at: now().addingTimeInterval(seconds), gap: Int(seconds), times: times)
        planned = item
        func line(_ length: String) -> String {
            Copy.text(
                "remind.said.every", length, String(times), words, text.when(item.at, from: now()), text.when(item.last, from: now()))
        }
        return .ready(readBack: line(text.screen(gap)), spoken: line(text.spoken(gap)), needsYes: true)
    }

    func carryOut(_ request: ThingRequest) throws -> ThingOutcome {
        if request == ReminderQuestion.request { return readOut() }
        // The first time can pass while a yes is awaited.
        guard let item = planned, item.at > now(), book.keep(item) else { throw TooLate() }
        planned = nil
        let done = Copy.text("remind.said.done")
        return ThingOutcome(message: [done, warning].compactMap(\.self).joined(separator: " "), undo: { [book] in
            book.remove(item.id)
            Task { await book.schedule() }
        })
    }

    /// Never promise an alert that will not come.
    private var warning: String? {
        switch book.permission {
        case .denied: Copy.text("remind.said.off")
        case .notAsked: Copy.text("remind.said.allow")
        case .allowed:
            book.list.alerts(after: now()).count > ReminderList.mostAlerts
                ? Copy.text("remind.said.later", String(ReminderList.mostAlerts)) : nil
        }
    }

    // MARK: "What are my reminders?"

    private static let mostRead = 3

    private func readOut() -> ThingOutcome {
        let date = now()
        let coming = book.list.inOrder(at: date).compactMap { item in item.next(after: date).map { (item.words, $0) } }
        guard !coming.isEmpty else { return ThingOutcome(message: Copy.text("remind.said.none")) }
        let count = ProtocolText().counted("remind.said.count", coming.count)
        let lines = coming.map { Copy.text("remind.said.line", text.when($1, from: date), $0) }
        let screen = ([count] + lines).joined(separator: "\n")
        let off = book.permission == .allowed ? nil : Copy.text(book.permission == .denied ? "remind.off" : "remind.said.notAsked")
        guard isPrivate() else {
            return ThingOutcome(
                message: [screen, off].compactMap(\.self).joined(separator: "\n"),
                spoken: [count, Copy.text("remind.said.onScreen"), off].compactMap(\.self).joined(separator: " "))
        }
        let more = coming.count > Self.mostRead ? Copy.text("remind.said.more") : nil
        let spoken = ([count] + lines.prefix(Self.mostRead)).joined(separator: "\n")
        return ThingOutcome(
            message: [screen, off].compactMap(\.self).joined(separator: "\n"),
            spoken: [spoken, more, off].compactMap(\.self).joined(separator: " "))
    }
}


/// Days and times in words, so nobody has to work out which nine is meant.
struct ReminderTalk {
    private let quantities = CalculationText().quantities

    func clock(_ date: Date) -> String { date.formatted(date: .omitted, time: .shortened) }

    /// "Tomorrow, Thursday, at 9:00 AM". The weekday settles what tomorrow is just after midnight.
    func when(_ date: Date, from now: Date) -> String {
        let calendar = Calendar.current
        if calendar.isDate(date, inSameDayAs: now) { return Copy.text("remind.said.today", clock(date)) }
        let days = calendar.dateComponents([.day], from: calendar.startOfDay(for: now), to: calendar.startOfDay(for: date)).day ?? 0
        let weekday = date.formatted(.dateTime.weekday(.wide))
        if days == 1 { return Copy.text("remind.said.tomorrow", weekday, clock(date)) }
        let day = days < 7 ? weekday : date.formatted(.dateTime.weekday(.wide).month(.wide).day())
        return Copy.text("remind.said.day", day, clock(date))
    }

    func screen(_ time: TimeSpan) -> String { quantities.screen(.time(time), field: .elapsedTime) }
    func spoken(_ time: TimeSpan) -> String { quantities.spoken(.time(time), field: .elapsedTime) }
}
