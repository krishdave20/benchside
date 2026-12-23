import Foundation
import Observation

/// The one saved profile. It stays on the phone.
@MainActor @Observable final class ProfileKeeper {
    var profile: Profile {
        didSet { defaults.set(try? JSONEncoder().encode(profile), forKey: Self.key) }
    }

    @ObservationIgnored private let defaults: UserDefaults
    private static let key = "profile"

    init(defaults: UserDefaults = .standard) {
        self.defaults = defaults
        profile = defaults.data(forKey: Self.key).flatMap { try? JSONDecoder().decode(Profile.self, from: $0) } ?? Profile()
    }

    /// Keeps the first initials somebody types, for next time. Later ones on a bottle may be a
    /// labmate's, so they change nothing here.
    func remember(initials: String?) {
        guard let initials, profile.initials == nil else { return }
        profile.typedInitials = initials
    }
}
