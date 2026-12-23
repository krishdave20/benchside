import Foundation

/// What the day has to say. One place elsewhere decides whether it is said. The same things are on
/// screen in Plan my day and at the end of a session.
@MainActor final class DayCues: SpokenUpdateSource {
    private let book: DayBook
    private let leaving: LeavingBook
    private let log: SessionLog
    private let board: TimerBoard
    private let now: () -> Date

    init(book: DayBook, leaving: LeavingBook, log: SessionLog, board: TimerBoard, now: @escaping () -> Date = { .now }) {
        self.book = book
        self.leaving = leaving
        self.log = log
        self.board = board
        self.now = now
    }

    var spokenUpdates: [SpokenUpdate] {
        book.cues(
            session: log.current, last: log.past.first, timers: board.timers, leaving: leaving.list, leads: .saved(), at: now()
        ).map {
            SpokenUpdate(id: $0.id, topic: topic($0.kind), due: $0.due, expires: $0.expires, text: words($0.kind), openText: openWords($0.kind))
        }
    }

    /// The answer to "getting coffee" or "how long have I got?".
    func howLongAway() -> String {
        let look = book.benchBreak(board.timers, at: now())
        let text = PlanText()
        var said: [String] = []
        if !look.now.isEmpty {
            said.append(Copy.text("say.break.now", list(look.now.map(text.reason))))
        } else if let next = look.next {
            // Rounded down, so nobody counts on a minute they do not have.
            let left = text.spokenMinutes(Int(next.date.timeIntervalSince(now())), up: false)
            said.append(Copy.text(next.isEstimate ? "say.break.about" : "say.break.left", left, text.reason(next.reason)))
        }
        if !look.uncounted.isEmpty { said.append(Copy.text("say.break.uncounted", list(look.uncounted.map(text.reason)))) }
        return said.isEmpty ? Copy.text("break.none") : said.joined(separator: " ")
    }

    private func topic(_ kind: DayCue.Kind) -> SpokenUpdate.Topic {
        if case .headingOut = kind { .reminder } else { .plan }
    }

    /// The list is the person's own, so a room only hears that there is one.
    private func openWords(_ kind: DayCue.Kind) -> String? {
        guard case .headingOut(let ends, let items) = kind, !items.isEmpty else { return nil }
        return [ends.isEmpty ? nil : words(.headingOut(ends, list: [])), Copy.text("say.leaving.open")].compactMap(\.self).joined(separator: " ")
    }

    private func words(_ kind: DayCue.Kind) -> String {
        switch kind {
        case .wayIn(let planned, let open):
            return [
                planned.isEmpty ? nil : Copy.text("say.today", list(planned)), open.isEmpty ? nil : Copy.text("say.open", list(open)),
            ].compactMap(\.self).joined(separator: " ")
        case .starts(let name, let date): return Copy.text("say.starts", name, clock(date))
        case .ready(let need, let name):
            return Copy.text(
                "say.ready", name, ReadyText().line(need.ahead.preparation, need.ahead.step, number: need.number, spoken: true))
        case .headingOut(let ends, let items):
            let running = ends.map { end in
                switch end {
                case .timer(_, let name, let date):
                    date.map { Copy.text("say.running.until", TimerText().name(name), clock($0)) } ?? TimerText().name(name)
                }
            }
            return [
                running.isEmpty ? nil : Copy.text("say.running", list(running)),
                items.isEmpty ? nil : Copy.text("say.leaving", items.joined(separator: ". ")),
            ].compactMap(\.self).joined(separator: " ")
        }
    }

    private func clock(_ date: Date) -> String { date.formatted(date: .omitted, time: .shortened) }
    private func list(_ words: [String]) -> String { words.formatted(.list(type: .and)) }
}
