import Foundation

/// One bottle or tube that somebody made and labeled.
struct Stock: Identifiable, Hashable, Codable, Sendable, Stored {
    let id: UUID
    var name: String
    var concentration: LabelConcentration
    /// Anything else that tells it apart from its twin.
    var note: String?
    // Bottles saved before these three existed have none of them. Reading a missing optional gives
    // nil, and the app shows nothing for it. It never fills one in for an old bottle.
    var location: UUID?
    var made: CalendarDay?
    /// Kept as text, so a new name in the profile leaves old labels as they were.
    var initials: String?

    init(
        id: UUID = UUID(), name: String, concentration: LabelConcentration, note: String? = nil,
        location: UUID? = nil, made: CalendarDay? = nil, initials: String? = nil
    ) {
        self.id = id
        self.name = name
        self.concentration = concentration
        self.note = note
        self.location = location
        self.made = made
        self.initials = initials
    }

    /// True when nothing on the two labels, or where they are kept, tells them apart.
    func looksLike(_ other: Stock) -> Bool {
        name.lowercased() == other.name.lowercased() && concentration == other.concentration
            && note?.lowercased() == other.note?.lowercased() && location == other.location && made == other.made
            && initials?.lowercased() == other.initials?.lowercased()
    }
}
