import Foundation

/// Who uses this phone. Both parts are optional, and nothing waits for them.
struct Profile: Hashable, Codable, Sendable {
    var name: String?
    /// Typed by hand. These win over the ones worked out from the name.
    var typedInitials: String?

    var initials: String? { typedInitials ?? name.flatMap(Self.initials) }

    /// "Ada-Marie Test" gives "AMT". Nil if any part is in a script without capital letters, such
    /// as Chinese or Arabic, because a first letter is not how those names are shortened.
    static func initials(of name: String) -> String? {
        var letters = ""
        for part in name.split(whereSeparator: { $0.isWhitespace || "-‐‑".contains($0) }) {
            // Skips quotes and brackets, and leaves out parts like "3rd".
            guard let first = part.first(where: { $0.isLetter || $0.isNumber }), first.isLetter else { continue }
            guard first.isCased else { return nil }
            letters += first.uppercased()
        }
        return letters.isEmpty ? nil : letters
    }
}
