import Foundation

/// What went wrong, in the person's words, and which app and phone it was on. It is only text, and the
/// page shows all of it. Nothing about the person or their work is added.
struct Report: Equatable {
    static let draftKey = "reportDraft"

    var words: String
    var version: String?
    var build: String?
    /// Such as "iOS 18.1".
    var system: String

    var isEmpty: Bool { words.isBlank }

    var text: String {
        let app = version.map { version in "Erlen \(version)" + (build.map { " (\($0))" } ?? "") } ?? "Erlen"
        return [words.trimmed, "\(app), \(system)"].filter { !$0.isEmpty }.joined(separator: "\n\n")
    }
}
