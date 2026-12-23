import Foundation

/// How finished a version is.
enum ReleaseStage: String, CaseIterable, Hashable, Sendable {
    /// Being tried out. It may not have passed every test.
    case testing
    /// Passed its tests, and features are still landing.
    case alpha
    /// The features are in. Other labs try it and find what is broken.
    case beta
    /// In the App Store.
    case main
}

/// A version number, such as 0.1.7. Compared by number, so 0.10 comes after 0.9.
struct VersionNumber: Hashable, Comparable, Sendable, CustomStringConvertible {
    let parts: [Int]

    /// Nil unless it is two or three whole numbers with dots between them.
    init?(_ text: String) {
        let parts = text.split(separator: ".", omittingEmptySubsequences: false).map { Int($0) }
        guard (2...3).contains(parts.count), parts.allSatisfy({ ($0 ?? -1) >= 0 }) else { return nil }
        self.parts = parts.compactMap(\.self)
    }

    var description: String { parts.map(String.init).joined(separator: ".") }

    static func < (a: Self, b: Self) -> Bool { a.parts.lexicographicallyPrecedes(b.parts) }
}

/// One version of the app and what came with it.
///
/// To ship a new one, add it at the top and set MARKETING_VERSION in the project to the same
/// number. A test fails if they differ. The build number is not written here: it is the number of
/// commits so far, and the build puts it in the app.
struct Release: Identifiable, Hashable, Sendable {
    let version: String
    let stage: ReleaseStage
    /// Year, month, day.
    let date: String
    let news: [News]

    var id: String { version }

    static let all = [
        Release(version: "0.1.13", stage: .alpha, date: "2026-12-23", news: [.talking, .planned, .stepHelp, .shelf, .howto, .connected, .naturalVoice, .takeItOut, .hearsMe, .readyMade, .tapErlen]),
        Release(version: "0.1.12", stage: .alpha, date: "2026-12-23", news: [.choosing, .pausing]),
        Release(version: "0.1.11", stage: .alpha, date: "2026-12-23", news: [.filling, .dumping, .reminding]),
        Release(version: "0.1.10", stage: .alpha, date: "2026-12-23", news: [
            .hearsYou, .outside, .following, .loading, .samples, .boxes, .filing, .writeUp, .passing, .ahead, .calendars, .speaking, .kits, .toolbox, .bottles, .backup, .yours, .leaving, .fun,
        ]),
        Release(version: "0.1.9", stage: .alpha, date: "2026-12-23", news: [.topics, .book]),
        Release(version: "0.1.8", stage: .alpha, date: "2026-12-23", news: [.meetings, .again, .pipettes]),
        Release(version: "0.1.7", stage: .alpha, date: "2026-12-23", news: [.planning]),
        Release(version: "0.1.6", stage: .alpha, date: "2026-12-23", news: [.hearing]),
        Release(version: "0.1.5", stage: .alpha, date: "2026-12-23", news: [.versions]),
        Release(version: "0.1.4", stage: .alpha, date: "2026-12-23", news: [.dressing, .account]),
        Release(version: "0.1.3", stage: .alpha, date: "2026-12-23", news: [.label, .settings]),
        Release(version: "0.1.2", stage: .alpha, date: "2026-12-23", news: [.protocols, .locations, .deleting]),
        Release(version: "0.1.1", stage: .alpha, date: "2026-12-23", news: [.sessions, .stocks]),
        Release(version: "0.1", stage: .alpha, date: "2026-12-22", news: [.voice]),
    ]

    static var current: Release { all[0] }

    /// Read at noon in the person's own calendar, so it is the same day everywhere.
    var day: Date? {
        let parts = date.split(separator: "-").compactMap { Int($0) }
        guard parts.count == 3 else { return nil }
        return Calendar(identifier: .gregorian)
            .date(from: DateComponents(year: parts[0], month: parts[1], day: parts[2], hour: 12))
    }
}
