import Foundation

/// One bottle or tube that somebody made and labeled.
struct Stock: Identifiable, Hashable, Codable, Sendable, Stored {
    let id: UUID
    var name: String
    /// Nil for a bottle whose label gives none, such as media or ethanol. Never filled in or guessed.
    var concentration: LabelConcentration?
    /// Anything else that tells it apart from its twin.
    var note: String?
    // Bottles saved before these three existed have none of them. Reading a missing optional gives
    // nil, and the app shows nothing for it. It never fills one in for an old bottle.
    var location: UUID? {
        // Runs for every later change, but not while the bottle is made or read from the file.
        didSet { if location != oldValue { spot = nil } }
    }
    /// The spot in the box, such as C4.
    var spot: Well?
    var made: CalendarDay?
    /// The expiry date on the label, if the person typed it in. Nothing works one out.
    var expires: CalendarDay?
    /// Kept as text, so a new name in the profile leaves old labels as they were.
    var initials: String?
    /// One day for each time it was thawed. Nil for a bottle nobody counts, and for old ones.
    var thaws: [CalendarDay]?
    /// How many thaws the person allows. The app never suggests a number.
    var thawLimit: Int?

    init(
        id: UUID = UUID(), name: String, concentration: LabelConcentration? = nil, note: String? = nil,
        location: UUID? = nil, spot: Well? = nil, made: CalendarDay? = nil, initials: String? = nil,
        expires: CalendarDay? = nil
    ) {
        self.id = id
        self.name = name
        self.concentration = concentration
        self.note = note
        self.location = location
        self.spot = spot
        self.made = made
        self.initials = initials
        self.expires = expires
    }

    /// True when nothing on the two labels, or where they are kept, tells them apart.
    func looksLike(_ other: Stock) -> Bool {
        name.lowercased() == other.name.lowercased() && concentration == other.concentration
            && note?.lowercased() == other.note?.lowercased() && place == other.place && made == other.made
            && initials?.lowercased() == other.initials?.lowercased() && expires == other.expires
    }
}
