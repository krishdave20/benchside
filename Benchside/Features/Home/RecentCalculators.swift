/// The last few calculators opened, newest first, kept as text in the settings.
enum RecentCalculators {
    /// No dot in it. SwiftUI does not notice changes to a key that has one.
    static let key = "recentCalculators"
    private static let most = 4

    static func read(_ saved: String) -> [Calculator] {
        saved.split(separator: ",").compactMap { Calculator(rawValue: String($0)) }
    }

    static func adding(_ calculator: Calculator, to saved: String) -> String {
        ([calculator] + read(saved).filter { $0 != calculator }).prefix(most).map(\.rawValue).joined(separator: ",")
    }
}
