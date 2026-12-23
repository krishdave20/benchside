import Foundation

/// One bottle or tube that somebody made and labeled.
struct Stock: Identifiable, Hashable, Codable, Sendable {
    let id: UUID
    var name: String
    var concentration: LabelConcentration
    /// Where it is kept, or anything else that tells it apart from its twin.
    var note: String?

    init(id: UUID = UUID(), name: String, concentration: LabelConcentration, note: String? = nil) {
        self.id = id
        self.name = name
        self.concentration = concentration
        self.note = note
    }

    /// True when nothing on the two labels tells them apart.
    func looksLike(_ other: Stock) -> Bool {
        name.lowercased() == other.name.lowercased() && concentration == other.concentration
            && note?.lowercased() == other.note?.lowercased()
    }
}
