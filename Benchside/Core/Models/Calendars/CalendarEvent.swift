import Foundation

/// What the iPhone lets the app do with calendars.
enum CalendarAccess: Hashable, Sendable {
    case notAsked, full
    /// The person chose "Add Events Only" in the iPhone's Settings. Nothing can be read.
    case addOnly
    case denied
    /// Blocked by Screen Time or by whoever manages the phone, so the person may not be able to change it.
    case restricted
}

/// One calendar on the iPhone, and the account it came with.
struct CalendarInfo: Identifiable, Hashable, Sendable {
    let id: String
    let name: String
    let account: String
    /// Two accounts can have the same name.
    let accountID: String
}

/// The calendars of one account, such as iCloud or Google.
struct CalendarAccount: Identifiable, Hashable, Sendable {
    let id: String
    let name: String
    let calendars: [CalendarInfo]

    static func grouped(_ calendars: [CalendarInfo]) -> [CalendarAccount] {
        Dictionary(grouping: calendars, by: \.accountID).map { id, calendars in
            CalendarAccount(id: id, name: calendars.first?.account ?? "", calendars: calendars.sorted { inOrder(($0.name, $0.id), ($1.name, $1.id)) })
        }
        .sorted { inOrder(($0.name, $0.id), ($1.name, $1.id)) }
    }

    /// By name. The id keeps two with the same name from swapping places.
    private static func inOrder(_ a: (String, String), _ b: (String, String)) -> Bool {
        let order = a.0.localizedStandardCompare(b.0)
        return order == .orderedSame ? a.1 < b.1 : order == .orderedAscending
    }
}

/// One event, or one time of an event that repeats. It lives in memory only and is not `Codable`,
/// so it cannot be saved by accident. It has no room for guests, notes, places or links.
struct CalendarEvent: Identifiable, Hashable, Sendable {
    let calendar: String
    /// The same for every time a repeating event happens.
    let series: String
    /// From the calendar's server. It outlives `series` when the phone syncs from scratch.
    let external: String?
    /// When this one was first meant to happen. It stays the same if only this one is moved. Nil
    /// if the event does not repeat.
    let occurrence: Date?
    let title: String
    let start: Date
    let end: Date
    var isAllDay = false
    var isFree = false
    var isCanceled = false
    /// The person said no to it.
    var isDeclined = false

    var id: String { occurrence.map { "\(series)@\(Int($0.timeIntervalSinceReferenceDate))" } ?? series }

    /// Something to be at, at a time.
    var isMeeting: Bool { !isAllDay && !isCanceled && !isDeclined && end > start }

    /// Keeps hands away from the bench.
    var isBusy: Bool { isMeeting && !isFree }

    /// Whole words in the title only. It is a hint in a list, and nothing is added because of it.
    var soundsLikeLabMeeting: Bool {
        let words = " " + title.lowercased().split { !$0.isLetter && !$0.isNumber }.joined(separator: " ") + " "
        return Self.labMeetingWords.contains { words.contains(" \($0) ") }
    }

    private static let labMeetingWords = [
        "lab meeting", "labmeeting", "lab mtg", "group meeting", "group mtg", "subgroup", "one to one", "one on one", "1 1",
        "pi meeting", "meeting with pi",
    ]
}
