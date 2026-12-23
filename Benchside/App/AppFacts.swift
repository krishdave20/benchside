import Foundation

/// Facts about the app itself. The address may change, so it is written down only here.
enum AppFacts {
    /// Opens in the browser. The app itself never goes online.
    static let website = URL(string: "https://erlen-app.vercel.app")

    /// Read from the app itself, such as "0.5.1".
    static var version: String? { fact("CFBundleShortVersionString") }
    /// The number of commits when the app was built. It goes up with every change.
    static var build: String? { fact("CFBundleVersion") }

    private static func fact(_ key: String) -> String? { Bundle.main.infoDictionary?[key] as? String }
}
