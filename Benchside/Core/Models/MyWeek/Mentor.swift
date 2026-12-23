import Foundation

/// What the person calls whoever they answer to. It is chosen once and used on every page.
enum Mentor: Hashable, Sendable {
    case pi, advisor, mentor
    case name(String)

    /// The ones that need no typing.
    static let common: [Mentor] = [.pi, .advisor, .mentor]
    private static let namePrefix = "name:"

    /// For saving. The prefix keeps somebody called Advisor a name.
    var saved: String {
        switch self {
        case .pi: "pi"
        case .advisor: "advisor"
        case .mentor: "mentor"
        case .name(let name): Self.namePrefix + name
        }
    }

    /// Anything unknown or blank is a PI.
    init(saved: String?) {
        switch saved {
        case "advisor": self = .advisor
        case "mentor": self = .mentor
        case let saved? where saved.hasPrefix(Self.namePrefix):
            self = String(saved.dropFirst(Self.namePrefix.count)).nilIfBlank.map(Mentor.name) ?? .pi
        default: self = .pi
        }
    }
}
