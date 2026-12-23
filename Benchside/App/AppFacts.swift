import Foundation

/// Facts about the app itself. The address may change, so it is written down only here.
enum AppFacts {
    /// Opens in the browser. The app itself never goes online.
    static let website = URL(string: "https://erlen-app.vercel.app")

    /// Version and build, read from the app, such as "0.1 (1)".
    static var version: String {
        let info = Bundle.main.infoDictionary
        let version = info?["CFBundleShortVersionString"] as? String
        let build = (info?["CFBundleVersion"] as? String).map { "(\($0))" }
        return [version, build].compactMap(\.self).joined(separator: " ")
    }
}
