import Foundation

/// Who uses this phone. Every part is optional, and nothing waits for them. It stays on the phone.
struct Profile: Hashable, Codable, Sendable {
    var name: String?
    /// Typed by hand. These win over the ones worked out from the name.
    var typedInitials: String?
    /// Empty if none were picked.
    var fields: Set<LabField> = []
    /// Empty if nothing was picked.
    var work: Set<BenchWork> = []
    var experience: ResearchExperience?
    /// True once the person has made an account. A name typed in Settings alone does not make one.
    var isAccount = false

    /// What Erlen calls them: the first part of the name.
    var callName: String? { name?.split(whereSeparator: \.isWhitespace).first.map(String.init) }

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

extension Profile {
    /// Written by hand because a profile saved by an older version has only some of these, and one
    /// from a newer version could hold a field this one does not know. Neither may lose the name.
    init(from decoder: any Decoder) throws {
        let values = try decoder.container(keyedBy: CodingKeys.self)
        name = try values.decodeIfPresent(String.self, forKey: .name)
        typedInitials = try values.decodeIfPresent(String.self, forKey: .typedInitials)
        fields = Set((try values.decodeIfPresent([String].self, forKey: .fields) ?? []).compactMap(LabField.init))
        work = Set((try values.decodeIfPresent([String].self, forKey: .work) ?? []).compactMap(BenchWork.init))
        experience = try values.decodeIfPresent(String.self, forKey: .experience).flatMap(ResearchExperience.init)
        isAccount = try values.decodeIfPresent(Bool.self, forKey: .isAccount) ?? false
    }
}
