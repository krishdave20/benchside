import Foundation

/// Something Erlen could say without being asked, such as "Spin's done. Next: add the buffer."
///
/// The feature that makes one only says what is true and when. It never decides whether to speak:
/// one place does that, from the person's setting, their headphones and what else is going on.
struct SpokenUpdate: Identifiable, Hashable, Sendable {
    /// What it is about. If several are due together, this is also the order they are said in.
    enum Topic: Int, Hashable, Sendable, CaseIterable, Comparable {
        case timer, step, sample, plan, reminder

        static func < (a: Self, b: Self) -> Bool { a.rawValue < b.rawValue }
    }

    /// The same for the same moment every time it is asked for, so nothing is said twice.
    let id: String
    let topic: Topic
    let due: Date
    /// After this it is old news, and is dropped.
    let expires: Date
    /// The finished sentence. Names and numbers in it come from saved data.
    let text: String
    /// Said instead of `text` without headphones, when other people may hear it.
    var openText: String?

    func isCurrent(at date: Date) -> Bool { due <= date && date < expires }
}

/// A part of the app with things worth saying.
@MainActor protocol SpokenUpdateSource: AnyObject {
    /// Everything that is due, or will be, as things stand now. Asking changes nothing.
    var spokenUpdates: [SpokenUpdate] { get }
}
