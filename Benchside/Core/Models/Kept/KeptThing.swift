import Foundation

/// Something the person saved, as it was saved. Search gives these back, so every number and date
/// in an answer comes from the saved item. Tubes and plates join here later.
enum KeptThing: Identifiable, Hashable, Sendable {
    enum Kind: String, CaseIterable, Sendable { case topic, session, note, stock, location, kit, recipe }

    case topic(Topic)
    case session(Session)
    case note(LogEntry)
    case stock(Stock)
    case location(Location)
    case kit(ReagentKit)
    case recipe(Recipe)

    var id: UUID {
        switch self {
        case .topic(let topic): topic.id
        case .session(let session): session.id
        case .note(let note): note.id
        case .stock(let stock): stock.id
        case .location(let location): location.id
        case .kit(let kit): kit.id
        case .recipe(let recipe): recipe.id
        }
    }

    var name: String {
        switch self {
        case .topic(let topic): topic.name
        // Empty if it has no title. The screen then shows the date.
        case .session(let session): session.title ?? ""
        case .note(let note): note.note?.text ?? ""
        case .stock(let stock): stock.name
        case .location(let location): location.name
        case .kit(let kit): kit.name
        case .recipe(let recipe): recipe.name
        }
    }

    var kind: Kind {
        switch self {
        case .topic: .topic
        case .session: .session
        case .note: .note
        case .stock: .stock
        case .location: .location
        case .kit: .kit
        case .recipe: .recipe
        }
    }
}

/// What to look for. Everything is optional, and each part narrows the result.
struct KeptQuery: Hashable, Sendable {
    var kinds = Set(KeptThing.Kind.allCases)
    var name: String?
    /// As the person said it. Things deeper inside it count too. Only bottles, kits and
    /// locations are ever in a location.
    var location: String?
    /// The day something was made, started or written. Things with no date never match, because
    /// nobody knows when that was.
    var made: ClosedRange<CalendarDay>?
}

enum KeptAnswer: Hashable, Sendable {
    /// Empty if nothing matches.
    case found([KeptThing])
    /// The words fit several locations, so the person has to choose.
    case whichLocation([Location])
    case noSuchLocation(String)
}
