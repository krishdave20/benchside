import Foundation

/// How long before a step to say what it needs. The person sets this for each kind. The app doesn't
/// know how long their equipment takes, so every kind starts with the same number.
struct ReadyLeads: Hashable, Sendable {
    static let usual = 10
    static let range = 0...180
    static let step = 5

    var minutes: [Preparation.Kind: Int] = [:]

    func seconds(_ kind: Preparation.Kind) -> TimeInterval { Double(minutes[kind] ?? Self.usual) * 60 }

    static func key(_ kind: Preparation.Kind) -> String { "protocol.ready.lead.\(kind.rawValue)" }

    static func saved(in defaults: UserDefaults = .standard) -> ReadyLeads {
        var leads = ReadyLeads()
        for kind in Preparation.Kind.allCases { leads.minutes[kind] = defaults.object(forKey: key(kind)) as? Int }
        return leads
    }
}
