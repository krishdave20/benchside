import Foundation

/// What a location is. It decides the drawing, and whether things in it can have a spot. Optional:
/// a location without one works the same.
enum LocationKind: String, Codable, CaseIterable, Identifiable, Sendable {
    case room, fridge, freezer, shelf, rack, box, plate, other

    var id: Self { self }

    /// These have rows and columns.
    var hasSpots: Bool { self == .rack || self == .box || self == .plate }

    /// A kind from a newer version counts as other, so the location itself still opens.
    init(from decoder: any Decoder) throws {
        self = LocationKind(rawValue: try decoder.singleValueContainer().decode(String.self)) ?? .other
    }
}

/// Where one thing is: a location, and a spot in it if the location has them.
struct Place: Hashable, Sendable {
    var location: UUID?
    var spot: Well?

    init(_ location: UUID? = nil, _ spot: Well? = nil) {
        self.location = location
        self.spot = spot
    }
}
