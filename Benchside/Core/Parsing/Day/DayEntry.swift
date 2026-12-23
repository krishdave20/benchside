import Foundation

/// One line of what somebody wants to do today, as the app understood it. Nothing in it is guessed:
/// what was not clear is in `doubts`, and the words stay as they were typed.
struct DayEntry: Hashable, Sendable {
    enum What: Hashable, Sendable {
        case saved(UUID)
        case task
        /// It could be any of these protocols, or just a task.
        case unsure([UUID])
    }

    enum After: Hashable, Sendable {
        /// Another line of the same text, by its place.
        case line(Int)
        /// Something in the plan already.
        case planned(UUID)
        case meeting(String)
        case lunch
    }

    enum Doubt: Hashable, Sendable {
        /// This time of day is over, in minutes after midnight.
        case over(Int)
        /// A protocol goes by its own steps, so the length was not used.
        case lengthUnused(Int)
    }

    /// As it was typed.
    let line: String
    /// Without the parts that say when and how long.
    var words: String
    var what = What.task
    /// When, in minutes after midnight.
    var minute: Int?
    /// How long, in minutes.
    var length: Int?
    var after: After?
    var isTomorrow = false
    var doubts: [Doubt] = []
}

/// Reads "miniprep", "PCR at 2", "email PI 20 min" and "gel after PCR", one thing per line.
struct DayEntryReader {
    struct Name: Hashable, Sendable {
        let id: UUID
        let name: String
    }

    struct Reading: Hashable, Sendable {
        var entries: [DayEntry] = []
        /// Headings, and boxes that were ticked already.
        var leftOut: [String] = []
    }

    var saved: [Name] = []
    /// What is in the plan already, for "after".
    var planned: [Name] = []
    var meetings: [(id: String, title: String)] = []
    /// Minutes after midnight.
    let now: Int

    func read(_ text: String) -> Reading {
        var reading = Reading()
        for row in PastedTable(text).rows {
            let line = row.cells.filter { !$0.isEmpty }.joined(separator: " ")
            if row.isHeading || row.isTicked { reading.leftOut.append(line) } else { reading.entries.append(entry(line)) }
        }
        for index in reading.entries.indices { findAfter(index, in: &reading.entries) }
        for index in reading.entries.indices { findProtocol(&reading.entries[index]) }
        return reading
    }

    private func entry(_ line: String) -> DayEntry {
        var when = DayWhen(line)
        when.read(now: now)
        var entry = DayEntry(line: line, words: when.rest.nilIfBlank ?? line)
        entry.isTomorrow = when.isTomorrow
        entry.length = when.length
        entry.minute = when.minute
        if let over = when.over { entry.doubts.append(.over(over)) }
        return entry
    }

    // MARK: After something

    /// "Look after the plants" stays as it is, because nothing in the plan is called that.
    private func findAfter(_ index: Int, in entries: inout [DayEntry]) {
        let words = entries[index].words
        guard let match = words.firstMatch(of: /^(.+?)[,\s]+(?:and\s+then\s+|then\s+)?after\s+(.+)$/.ignoresCase()) else { return }
        let target = String(match.2)
        let lines = entries.indices.filter { $0 != index }.map { place in
            // Without its own "after", since "PCR" is what "gel after PCR" means.
            (place, String(entries[place].words.split(separator: /\s+after\s+/.ignoresCase()).first ?? ""))
        }
        if Self.words(target) == ["lunch"] {
            entries[index].after = .lunch
        } else if let line = lines.first(where: { Self.isSame(target, $0.1) }) ?? only(lines.filter { Self.isPart(target, of: $0.1) }) {
            entries[index].after = .line(line.0)
        } else if let plan = planned.first(where: { Self.isSame(target, $0.name) }) ?? only(planned.filter { Self.isPart(target, of: $0.name) }) {
            entries[index].after = .planned(plan.id)
        } else if let meeting = only(meetings.filter { Self.isSame(target, $0.title) || Self.isPart(target, of: $0.title) }) {
            entries[index].after = .meeting(meeting.id)
        } else {
            return
        }
        entries[index].words = String(match.1).trimmed
    }

    private func only<Thing>(_ found: [Thing]) -> Thing? { found.count == 1 ? found.first : nil }

    // MARK: Names

    private func findProtocol(_ entry: inout DayEntry) {
        let same = saved.filter { Self.isSame(entry.words, $0.name) }
        let part = saved.filter { Self.isPart(entry.words, of: $0.name) }
        if let one = only(same) ?? (same.isEmpty ? only(part) : nil) {
            entry.what = .saved(one.id)
        } else if !same.isEmpty || !part.isEmpty {
            entry.what = .unsure((same.isEmpty ? part : same).map(\.id))
        } else {
            // "PCR for plate 2" is likely that protocol, and "PCR paper" is not.
            let begins = saved.filter { !Self.words($0.name).isEmpty && Self.words(entry.words).starts(with: Self.words($0.name)) }
            if !begins.isEmpty { entry.what = .unsure(begins.map(\.id)) }
        }
        if case .saved = entry.what, let length = entry.length {
            entry.doubts.append(.lengthUnused(length))
            entry.length = nil
        }
    }

    private static let small: Set = ["the", "a", "an", "my", "do", "run", "start", "some", "another"]

    static func words(_ text: String) -> [String] {
        let all = text.lowercased().split { !$0.isLetter && !$0.isNumber }.map(String.init)
        let kept = all.filter { !small.contains($0) }
        return kept.isEmpty ? all : kept
    }

    /// "Mini prep" and "Miniprep" are the same.
    static func isSame(_ one: String, _ other: String) -> Bool {
        let (one, other) = (words(one).joined(), words(other).joined())
        return !one.isEmpty && one == other
    }

    /// Every word typed begins a word of the name: "mini" or "gel" for a longer name.
    static func isPart(_ typed: String, of name: String) -> Bool {
        let (typed, name) = (words(typed), words(name))
        return !typed.isEmpty && typed.allSatisfy { word in
            name.contains(word) || word.count > 2 && name.contains { $0.hasPrefix(word) }
        }
    }
}
