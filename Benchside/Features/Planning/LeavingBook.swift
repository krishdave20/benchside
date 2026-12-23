import Foundation
import Observation

/// Keeps the Before you leave list on this phone.
///
/// An empty list is the same as having it turned off: nothing is asked at the end of a session.
@MainActor @Observable final class LeavingBook {
    private(set) var list: LeavingList
    /// Someone said no to making a list. It is not offered again, and stays reachable in Plan my day.
    private(set) var isDeclined: Bool
    private let defaults: UserDefaults
    private static let listKey = "leaving.list"
    private static let declinedKey = "leaving.declined"

    init(defaults: UserDefaults = .standard) {
        self.defaults = defaults
        list = defaults.data(forKey: Self.listKey).flatMap { try? JSONDecoder().decode(LeavingList.self, from: $0) } ?? LeavingList()
        isDeclined = defaults.bool(forKey: Self.declinedKey)
    }

    /// Every change is saved at once. Returns what `edit` returns.
    @discardableResult func change<Result>(_ edit: (inout LeavingList) -> Result) -> Result {
        var new = list
        let result = edit(&new)
        if new != list {
            list = new
            defaults.set(try? JSONEncoder().encode(new), forKey: Self.listKey)
        }
        return result
    }

    func clear() {
        (list, isDeclined) = (LeavingList(), false)
        for key in [Self.listKey, Self.declinedKey] { defaults.removeObject(forKey: key) }
    }

    func decline() {
        isDeclined = true
        defaults.set(true, forKey: Self.declinedKey)
    }
}
