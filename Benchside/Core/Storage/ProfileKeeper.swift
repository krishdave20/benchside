import Foundation
import Observation

/// The one saved profile. It stays on the phone.
@MainActor @Observable final class ProfileKeeper {
    var profile: Profile {
        didSet { defaults.set(try? JSONEncoder().encode(profile), forKey: Self.key) }
    }

    @ObservationIgnored private let defaults: UserDefaults
    private static let key = "profile"
    private static let offeredKey = "account.offered"

    init(defaults: UserDefaults = .standard) {
        self.defaults = defaults
        profile = defaults.data(forKey: Self.key).flatMap { try? JSONDecoder().decode(Profile.self, from: $0) } ?? Profile()
    }

    // MARK: The account

    /// True until the person makes an account or turns it down, so it opens by itself only until then.
    var offersAccount: Bool { !profile.isAccount && !defaults.bool(forKey: Self.offeredKey) }

    /// Only this one saved profile changes. Everything else in the app is in files of its own.
    func makeAccount(_ draft: Profile) { save(draft, asAccount: true) }

    /// Keeps what was already filled in, so skipping the rest loses nothing.
    func turnDownAccount(keeping draft: Profile) { save(draft, asAccount: false) }

    private func save(_ draft: Profile, asAccount isAccount: Bool) {
        var saved = draft
        saved.name = draft.name?.nilIfBlank
        saved.typedInitials = draft.typedInitials?.nilIfBlank
        saved.isAccount = isAccount
        profile = saved
        defaults.set(true, forKey: Self.offeredKey)
    }

    /// Clears the name, initials, fields, work and experience. Nothing asks for a new account afterwards.
    func deleteAccount() {
        turnDownAccount(keeping: Profile())
    }

    /// Keeps the first initials somebody types, for next time. Later ones on a bottle may be a
    /// labmate's, so they change nothing here.
    func remember(initials: String?) {
        guard let initials, profile.initials == nil else { return }
        profile.typedInitials = initials
    }
}
