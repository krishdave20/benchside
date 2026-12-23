import Foundation

/// Something the person saved, as it was saved. Search gives these back, so every number and date
/// in an answer comes from the saved item.
enum KeptThing: Identifiable, Hashable, Sendable {
    enum Kind: String, CaseIterable, Sendable {
        case savedProtocol, run, topic, session, note, meeting, plate, stock, location, kit, recipe
    }

    case savedProtocol(SavedProtocol)
    case run(FollowedRun)
    case topic(Topic)
    case session(Session)
    case note(LogEntry)
    case meeting(LabMeeting)
    case plate(PlateMap)
    case stock(Stock)
    case location(Location)
    case kit(ReagentKit)
    case recipe(Recipe)

    /// A plate has no hash of its own, and the id is enough for all of them.
    func hash(into hasher: inout Hasher) {
        hasher.combine(kind)
        hasher.combine(id)
    }

    var id: UUID {
        switch self {
        case .savedProtocol(let item): item.id
        case .run(let item): item.id
        case .meeting(let meeting): meeting.id
        case .plate(let map): map.id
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
        case .savedProtocol(let item): item.content.name
        case .run(let item): item.name
        // It has only a day and a kind, which the screen puts into words.
        case .meeting: ""
        case .plate(let map): map.name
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
        case .savedProtocol: .savedProtocol
        case .run: .run
        case .meeting: .meeting
        case .plate: .plate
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
