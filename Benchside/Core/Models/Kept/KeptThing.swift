import Foundation

/// Something the person saved, as it was saved. Search gives these back, so every number and date
/// in an answer comes from the saved item. Tubes and plates join here later.
enum KeptThing: Identifiable, Hashable, Sendable {
    enum Kind: String, CaseIterable, Sendable { case stock, location }

    case stock(Stock)
    case location(Location)

    var id: UUID {
        switch self {
        case .stock(let stock): stock.id
        case .location(let location): location.id
        }
    }

    var name: String {
        switch self {
        case .stock(let stock): stock.name
        case .location(let location): location.name
        }
    }

    var kind: Kind {
        switch self {
        case .stock: .stock
        case .location: .location
        }
    }
}

/// What to look for. Everything is optional, and each part narrows the result.
struct KeptQuery: Hashable, Sendable {
    var kinds = Set(KeptThing.Kind.allCases)
    var name: String?
    /// As the person said it. Things deeper inside it count too.
    var location: String?
    /// Things with no date never match, because nobody knows when they were made.
    var made: ClosedRange<CalendarDay>?
}

enum KeptAnswer: Hashable, Sendable {
    /// Empty if nothing matches.
    case found([KeptThing])
    /// The words fit several locations, so the person has to choose.
    case whichLocation([Location])
    case noSuchLocation(String)
}
