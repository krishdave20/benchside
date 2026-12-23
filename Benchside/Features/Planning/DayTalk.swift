import Foundation

/// The day in words, for the screen and for a voice alike.
struct DayAnswer: Hashable, Sendable {
    let text: String
    let spoken: String
}

/// Answers "what's next today" and "plan my day", and adds a line somebody said to the plan. Nothing in
/// here listens or speaks.
@MainActor struct DayTalk {
    let book: DayBook

    // MARK: What is next

    /// The next thing, up to two more after it, and what is in the way.
    func whatIsNext() -> DayAnswer {
        let look = book.look(at: book.now())
        book.remember(look.day)
        return answer { spoken in
            let text = DayLineText(look)
            let coming = Array(coming(look).prefix(3))
            var parts: [String] = []
            if let late = look.late { parts.append(Copy.text("day.late", text.time(late, spoken: spoken))) }
            if let first = coming.first, coming.contains(where: { $0.kind != .lunch }) { parts.append(Copy.text("day.say.sentence", next(first, look))) } else { parts.append(Copy.text("day.say.empty")) }
            if coming.count > 1, coming.contains(where: { $0.kind != .lunch }) {
                parts.append(Copy.text("day.say.then", list(coming.dropFirst().map { Copy.text("day.say.at", text.title($0), text.start($0)) })))
            }
            let unset = look.day.rows.filter { !$0.unset.isEmpty && !$0.placed.isEmpty }
            if !unset.isEmpty { parts.append(Copy.text("day.say.unset", list(unset.map(\.name)))) }
            let left = look.day.left.map(look.name)
            if !left.isEmpty { parts.append(Copy.text("day.say.left", list(left))) }
            return parts.joined(separator: " ")
        }
    }

    /// "Next: PCR, 2:00 PM", for the Bench. Nil if nothing was asked for today. The Bench has its own
    /// place for timers, and a to-do that was only filled in is not what the day is about.
    func nextLine(at date: Date) -> String? {
        let look = book.look(at: date)
        let extra = Set(look.day.tasks.filter(\.isExtra).map(\.id))
        let line = coming(look).first { line in
            switch line.kind {
            case .task(let id): !extra.contains(id)
            case .lunch, .timer: false
            default: true
            }
        }
        return line.map { next($0, look) }
    }

    /// What asks something of somebody. A wait does not.
    private func coming(_ look: DayBook.Look) -> [DayLine] {
        look.lines.filter { line in
            switch line.kind {
            case .wait, .leave: false
            // One that is on already is not next.
            case .meeting, .lunch: line.start > 0
            default: true
            }
        }
    }

    private func next(_ line: DayLine, _ look: DayBook.Look) -> String {
        let text = DayLineText(look)
        let isNow = look.day.date(line.start).timeIntervalSince(book.now()) < 60
        return isNow ? Copy.text("day.next.now", text.title(line)) : Copy.text("day.next", text.title(line), text.start(line))
    }

    // MARK: Adding

    /// Adds what was said, such as "PCR at 2", and says it back the way it was understood.
    func add(_ words: String) -> DayAnswer { adding(words).answer }

    /// The same, with a way to take it back.
    func adding(_ words: String) -> (answer: DayAnswer, undo: DayBook.Undo?) {
        let entries = book.read(words).entries
        guard !entries.isEmpty else { return (answer { _ in Copy.text("day.say.nothing") }, nil) }
        let (added, undo) = book.add(entries)
        let look = book.look(at: book.now())
        let said = answer { spoken in
            added.map { item in
                let text = DayLineText(look)
                let name = book.name(item.id) ?? item.entry.words
                var parts = [Copy.text("day.say.added", name, text.understood(item, plan: book.plan, spoken: spoken))]
                if case .unsure = item.entry.what { parts.append(Copy.text("day.say.unsure")) }
                parts += text.doubts(item.entry, spoken: spoken)
                if look.day.left.contains(item.id) { parts.append(Copy.text("day.say.left", name)) }
                return parts.joined(separator: " ")
            }.joined(separator: " ")
        }
        return (said, undo)
    }

    private func answer(_ words: (_ spoken: Bool) -> String) -> DayAnswer { DayAnswer(text: words(false), spoken: words(true)) }
    private func list(_ words: [String]) -> String { words.formatted(.list(type: .and)) }
}
