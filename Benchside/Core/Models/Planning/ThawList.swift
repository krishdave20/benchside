import Foundation

/// What a person has to take out of the freezer, by protocol, and whether they want to be reminded.
///
/// They mark each thing themselves. The app never decides that something is frozen, and never says
/// how long it takes to thaw.
///
/// Saved as JSON under these names. New properties have to be optional.
struct ThawList: Hashable, Codable, Sendable {
    struct Item: Identifiable, Hashable, Codable, Sendable {
        let id: UUID
        let protocolID: UUID
        /// The material that was marked. Nil for a line they wrote.
        var material: UUID?
        /// As it was called when it was marked.
        var words: String
    }

    var isOn = false
    /// When in the evening, in minutes after midnight.
    var time = 19 * 60
    private(set) var items: [Item] = []

    func items(for protocolID: UUID) -> [Item] { items.filter { $0.protocolID == protocolID } }

    func isMarked(_ material: Material.ID, in protocolID: UUID) -> Bool {
        items.contains { $0.protocolID == protocolID && $0.material == material }
    }

    /// Marks a material as frozen, or takes the mark away.
    mutating func toggle(_ material: Material, in protocolID: UUID) {
        if isMarked(material.id, in: protocolID) {
            items.removeAll { $0.protocolID == protocolID && $0.material == material.id }
        } else {
            items.append(Item(id: UUID(), protocolID: protocolID, material: material.id, words: material.name.trimmed))
        }
    }

    /// For something the protocol does not list. Blank words add nothing.
    mutating func add(_ words: String, to protocolID: UUID) {
        guard let words = words.nilIfBlank else { return }
        items.append(Item(id: UUID(), protocolID: protocolID, material: nil, words: words))
    }

    /// Returns the line, for Undo.
    @discardableResult mutating func remove(_ id: Item.ID) -> Item? {
        items.firstIndex { $0.id == id }.map { items.remove(at: $0) }
    }

    mutating func restore(_ item: Item) {
        if !items.contains(where: { $0.id == item.id }) { items.append(item) }
    }

    /// The evening before `day`, at the time they set.
    func evening(before day: Date, calendar: Calendar = .current) -> Date? {
        // By the calendar, since the day before a clock change is not 24 hours long.
        calendar.date(byAdding: .day, value: -1, to: calendar.startOfDay(for: day))
            .flatMap { calendar.date(bySettingHour: time / 60, minute: time % 60, second: 0, of: $0) }
    }

    /// What to say the evening before. Nil if it is off, nothing is marked, or that evening is over.
    func reminder(for protocols: [Planned], on day: Date, now: Date, calendar: Calendar = .current) -> ThawReminder? {
        guard isOn, let date = evening(before: day, calendar: calendar), date > now else { return nil }
        let words = protocols.flatMap { planned in items(for: planned.id).compactMap { planned.name(of: $0) } }
        var seen: Set<String> = []
        let once = words.filter { seen.insert($0.lowercased()).inserted }
        return once.isEmpty ? nil : ThawReminder(date: date, things: once)
    }

    /// A protocol in the plan that has not begun, with its materials as they are now.
    struct Planned: Sendable {
        let id: UUID
        let materials: [Material]

        /// A renamed material goes by its new name, and one that was deleted is not asked for.
        func name(of item: Item) -> String? {
            guard let material = item.material else { return item.words }
            return materials.first { $0.id == material }?.name.nilIfBlank
        }
    }
}

struct ThawReminder: Hashable, Sendable {
    let date: Date
    let things: [String]
}
