import Foundation

/// What is going on at the bench, one short fact each, for the chat. Every fact is something the app
/// already shows, in the same words.
@MainActor struct TalkScene {
    let guide: StepGuide
    let board: TimerBoard
    let helper: BenchHelper
    let reminders: ReminderBook
    let week: MyWeek
    let meetings: @MainActor () -> [PlanMeeting]
    var book: Reference? = BundledBook.shared
    var now: () -> Date = { .now }

    /// The model has little room, so there are only a few of each.
    private static let mostTimers = 4
    private static let mostToDos = 3
    private static let longestStep = 400

    func lines(about said: String) -> [String] {
        let date = now()
        var lines = ["It is \(date.formatted(.dateTime.weekday(.wide).month(.wide).day().hour().minute()))."]
        lines += steps
        lines += board.timers.runs.prefix(Self.mostTimers).map { helper.timeLeft($0).spoken }
        if let meeting = meetings().filter({ $0.end > date && !$0.isLeftOut }).min(by: { $0.start < $1.start }),
            Calendar.current.isDate(meeting.start, inSameDayAs: date)
        {
            lines.append("On the calendar: \(meeting.title) at \(time(meeting.start)).")
        }
        if let next = reminders.next, Calendar.current.isDate(next.at, inSameDayAs: date) {
            lines.append("Reminder at \(time(next.at)): \(next.item.words).")
        }
        let toDos = week.openToDos.compactMap(\.note?.text)
        if !toDos.isEmpty { lines.append("On their to-do list: \(toDos.prefix(Self.mostToDos).joined(separator: "; ")).") }
        return lines + facts(in: said)
    }

    private var steps: [String] {
        let runs = guide.desk.underWay
        guard let item = guide.shown ?? runs.first else { return [] }
        guard let step = item.run.current else { return ["They are at the end of the protocol \(item.name)."] }
        var lines = ["They are following the protocol \(item.name)."]
        lines.append(String(([guide.words.whole(step.step, in: item.run).text]).joined().prefix(Self.longestStep)))
        if let next = item.run.upNext { lines.append("The step after that: \(next.step.name).") }
        if runs.count > 1 { lines.append("Also under way: \(runs.filter { $0.id != item.id }.map(\.name).joined(separator: ", ")).") }
        return lines
    }

    /// What the science book has on the things that were named, so those numbers may be said.
    func facts(in said: String) -> [String] {
        guard let book else { return [] }
        let words = said.split { !($0.isLetter || $0.isNumber || $0 == "-") }.map(String.init)
        var found: [String] = []
        var used = IndexSet()
        for length in [3, 2, 1] {
            guard words.count >= length else { continue }
            for start in 0...(words.count - length) where used.isDisjoint(with: IndexSet(start..<start + length)) {
                let name = words[start..<start + length].joined(separator: " ")
                // Short words are often something else, as "in" is also the symbol of indium.
                guard name.count > 3 || name == name.uppercased() && name.count > 1, book.has(name) else { continue }
                used.insert(integersIn: start..<start + length)
                found.append("From the science book: \(BookTalk(book: book).answer(LookUp(subject: name, wanted: nil)).spoken)")
            }
        }
        return Array(found.prefix(2))
    }

    private func time(_ date: Date) -> String { date.formatted(date: .omitted, time: .shortened) }
}
