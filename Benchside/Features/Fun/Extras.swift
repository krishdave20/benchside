import Foundation
import Observation

/// Which extras are on, and the little that they keep. One for the whole app, because a page anywhere
/// may have to ask. Turning something off keeps what was saved with it.
@MainActor @Observable final class Extras {
    private(set) static var shared = Extras()
    /// After a restore, so that what this one still has in memory is not saved over it.
    static func readAgain() { shared = Extras() }

    private var bundles: Set<ExtraBundle> { didSet { save(bundles.map(\.rawValue), forKey: "extras.on") } }
    /// Single things turned off inside a bundle that is on.
    private var hidden: Set<FunExtra> { didSet { save(hidden.map(\.rawValue), forKey: "extras.hidden") } }
    /// "Get to know Erlen" brings extras up once in the life of the app.
    private(set) var wasAsked: Bool { didSet { defaults.set(wasAsked, forKey: "extras.asked") } }

    private(set) var stamped: Set<Session.ID> { didSet { save(stamped.map(\.uuidString), forKey: "extras.stamped") } }
    private(set) var tips: Int { didSet { defaults.set(tips, forKey: "extras.tips") } }
    private(set) var friends: Set<LabwareFriend> { didSet { save(friends.map(\.rawValue), forKey: "extras.friends") } }
    var bingo: BingoCard { didSet { defaults.set(try? JSONEncoder().encode(bingo), forKey: "extras.bingo") } }

    @ObservationIgnored private let defaults: UserDefaults

    init(defaults: UserDefaults = .standard) {
        self.defaults = defaults
        // Names from a newer version are left out, not guessed at.
        func names(_ key: String) -> [String] { defaults.stringArray(forKey: key) ?? [] }
        bundles = Set(names("extras.on").compactMap(ExtraBundle.init))
        hidden = Set(names("extras.hidden").compactMap(FunExtra.init))
        wasAsked = defaults.bool(forKey: "extras.asked")
        stamped = Set(names("extras.stamped").compactMap(UUID.init))
        tips = max(0, defaults.integer(forKey: "extras.tips"))
        friends = Set(names("extras.friends").compactMap(LabwareFriend.init))
        let card = defaults.data(forKey: "extras.bingo").flatMap { try? JSONDecoder().decode(BingoCard.self, from: $0) }
        var random = SystemRandomNumberGenerator()
        bingo = card.flatMap { $0.isUsable ? $0 : nil } ?? BingoCard(using: &random)
    }

    private func save(_ names: [String], forKey key: String) { defaults.set(names.sorted(), forKey: key) }

    // MARK: Switches

    func isOn(_ extra: FunExtra) -> Bool { bundles.contains { $0.extras.contains(extra) } && !hidden.contains(extra) }

    subscript(bundle: ExtraBundle) -> Bool {
        get { bundles.contains(bundle) }
        set { if newValue { bundles.insert(bundle) } else { bundles.remove(bundle) } }
    }

    /// The switch for one thing inside a bundle, whether or not the bundle is on.
    subscript(extra: FunExtra) -> Bool {
        get { !hidden.contains(extra) }
        set { if newValue { hidden.remove(extra) } else { hidden.insert(extra) } }
    }

    /// Those that are on, in the order they are listed.
    func shown(in bundle: ExtraBundle) -> [FunExtra] { bundle.extras.filter(isOn) }

    func markAsked() { if !wasAsked { wasAsked = true } }

    // MARK: What they keep

    func toggleStamp(_ session: Session.ID) {
        if stamped.remove(session) == nil { stamped.insert(session) }
    }

    func forgetStamps() { stamped = [] }

    func dropTip() { tips += 1 }
    func emptyTips() { tips = 0 }

    func newBingoCard() {
        var random = SystemRandomNumberGenerator()
        bingo = BingoCard(using: &random)
    }

    /// Friends who came out stay, even if what brought them out is deleted.
    func meet(_ out: Set<LabwareFriend>) {
        if !out.isSubset(of: friends) { friends.formUnion(out) }
    }
}
