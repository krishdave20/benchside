/// Something the app does not need. All of it is off until the person turns it on, and while it is off
/// no screen shows it. The raw values are saved, so do not rename them.
enum FunExtra: String, CaseIterable, Identifiable, Sendable {
    case diary, weather, friends, bingo, game, tips, excuses, stamp, sendOff

    var id: Self { self }
}

/// Extras come in bundles, so that the Features page has a few switches and not dozens. A new bundle
/// goes here and gets its own list of things.
enum ExtraBundle: String, CaseIterable, Identifiable, Sendable {
    case fun

    var id: Self { self }

    var extras: [FunExtra] {
        switch self {
        case .fun: FunExtra.allCases
        }
    }
}
