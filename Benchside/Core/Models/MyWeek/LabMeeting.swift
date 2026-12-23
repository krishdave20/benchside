import Foundation

/// A meeting to get ready for: when it is, what to say, and what came out of it.
///
/// Saved as JSON under these names. New properties have to be optional.
struct LabMeeting: Identifiable, Hashable, Codable, Sendable {
    enum Kind: String, Codable, Sendable, CaseIterable {
        case presenting, oneToOne, update

        /// What to go through, in the order it is said.
        var sections: [Section] {
            switch self {
            case .presenting: [.aim, .did, .saw, .next, .need]
            case .oneToOne: [.need, .did, .saw, .next]
            case .update: [.did, .saw, .next, .need]
            }
        }
    }

    enum Section: String, Codable, Sendable, CaseIterable {
        /// What the person was trying to find out.
        case aim
        case did, saw, next
        /// What they need from their PI.
        case need
    }

    /// The part of the record a point came from. Everything in it may have been deleted since.
    struct Source: Hashable, Codable, Sendable {
        var entry: LogEntry.ID?
        var session: Session.ID?
        var run: ProtocolRun.ID?
    }

    struct Point: Identifiable, Hashable, Codable, Sendable {
        let id: UUID
        let section: Section
        /// Starts as the words in the record. Changing them here leaves the record alone.
        var words: String
        /// Nil if it was written for the meeting.
        let source: Source?

        init(id: UUID = UUID(), _ section: Section, _ words: String, source: Source? = nil) {
            self.id = id
            self.section = section
            self.words = words
            self.source = source
        }
    }

    let id: UUID
    var kind: Kind
    var day: CalendarDay
    /// Minutes after midnight. Nil if no time was set.
    var minute: Int?
    /// How long it should take. Nil if nobody said.
    var targetMinutes: Int?
    /// Where to start gathering. Nil means since the meeting before.
    var since: CalendarDay?
    private(set) var points: [Point] = []
    /// Anything else that was said, written down afterward.
    var heard: String?
    /// Gaps the person does not want to see again. `RecordGap.id`.
    var hiddenGaps: Set<String> = []
    /// The event in the person's calendar this came from. Nil for one typed in by hand.
    var event: EventLink?

    init(id: UUID = UUID(), kind: Kind = .presenting, day: CalendarDay) {
        self.id = id
        self.kind = kind
        self.day = day
    }

    // MARK: When

    /// Nil without a time.
    func start(in zone: TimeZone = .current) -> Date? {
        guard let minute, (0..<24 * 60).contains(minute) else { return nil }
        var calendar = Calendar(identifier: .gregorian)
        calendar.timeZone = zone
        return calendar.date(
            from: DateComponents(year: day.year, month: day.month, day: day.day, hour: minute / 60, minute: minute % 60))
    }

    mutating func setTime(_ date: Date?, in zone: TimeZone = .current) {
        guard let date else { minute = nil; return }
        var calendar = Calendar(identifier: .gregorian)
        calendar.timeZone = zone
        let parts = calendar.dateComponents([.hour, .minute], from: date)
        minute = (parts.hour ?? 0) * 60 + (parts.minute ?? 0)
    }

    /// Where to start gathering: the day someone picked, or the meeting before this one, or a week back.
    func gatheringStart(among meetings: [LabMeeting], now: Date, in zone: TimeZone = .current) -> Date {
        var calendar = Calendar(identifier: .gregorian)
        calendar.timeZone = zone
        if let since { return calendar.startOfDay(for: since.date(in: zone)) }
        let before = meetings.filter { $0.id != id && $0.isBefore(self) }.max { $0.isBefore($1) }
        // Without a time, the whole day of the last meeting counts. Better twice than lost.
        if let before { return before.start(in: zone) ?? calendar.startOfDay(for: before.day.date(in: zone)) }
        let from = min(now, start(in: zone) ?? day.date(in: zone))
        return calendar.startOfDay(for: calendar.date(byAdding: .day, value: -7, to: from) ?? from)
    }

    func isBefore(_ other: LabMeeting) -> Bool { (day, minute ?? -1) < (other.day, other.minute ?? -1) }

    // MARK: Points

    /// The sections of this kind of meeting, and any other one that still has something in it.
    var sections: [Section] {
        kind.sections + Section.allCases.filter { section in
            !kind.sections.contains(section) && points.contains { $0.section == section }
        }
    }

    func points(in section: Section) -> [Point] { points.filter { $0.section == section } }

    /// In the order they are said.
    var ordered: [Point] { sections.flatMap(points(in:)) }

    /// Adds a point at the end of its section, or puts one back where it was.
    mutating func add(_ point: Point, at index: Int? = nil) {
        guard !points.contains(where: { $0.id == point.id }) else { return }
        points.insert(point, at: min(index ?? points.count, points.count))
    }

    /// Returns where it was, so it can go back there.
    @discardableResult mutating func remove(_ id: Point.ID) -> Int? {
        guard let index = points.firstIndex(where: { $0.id == id }) else { return nil }
        points.remove(at: index)
        return index
    }

    mutating func reword(_ id: Point.ID, _ words: String) {
        guard let words = words.nilIfBlank, let index = points.firstIndex(where: { $0.id == id }) else { return }
        points[index].words = words
    }

    /// Moves a point up or down in its own section. Returns false at either end.
    @discardableResult mutating func move(_ id: Point.ID, by steps: Int) -> Bool {
        guard let point = points.first(where: { $0.id == id }) else { return false }
        var section = points(in: point.section)
        guard let from = section.firstIndex(where: { $0.id == id }), section.indices.contains(from + steps) else { return false }
        section.insert(section.remove(at: from), at: from + steps)
        reorder(point.section, section)
        return true
    }

    /// The same as dragging rows in a list: `to` counts places before anything has moved.
    mutating func move(in section: Section, from: IndexSet, to: Int) {
        let old = points(in: section)
        guard from.allSatisfy(old.indices.contains), (0...old.count).contains(to) else { return }
        let moved = from.map { old[$0] }
        let before = old.indices.filter { $0 < to && !from.contains($0) }.map { old[$0] }
        let after = old.indices.filter { $0 >= to && !from.contains($0) }.map { old[$0] }
        reorder(section, before + moved + after)
    }

    private mutating func reorder(_ section: Section, _ new: [Point]) {
        points = points.filter { $0.section != section } + new
    }
}
