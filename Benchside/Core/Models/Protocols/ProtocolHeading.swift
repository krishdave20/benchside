import Foundation

/// Tells a heading from a step. Only the clear cases count, since a heading becomes a note on the
/// step under it.
struct ProtocolHeading: Hashable {
    let text: String
    let isMarkdown: Bool
    /// Only the capitals say that it is a heading.
    var isOnlyLoud = false

    /// `line` has no list marker.
    init?(_ line: String) {
        if let match = line.wholeMatch(of: /#{1,6}\s+(.+?)[\s#]*/) {
            self.init(text: String(match.1), isMarkdown: true)
            return
        }
        guard line.count <= 60, !line.contains("\t"), !line.hasPrefix("|") else { return nil }
        let isKnown = Self.isKnown(line)
        let isPart = line.contains(/^(?:day|part|section|phase|stage)\s+(?:\d{1,2}|[A-Z]|[IVX]+)\s*(?:$|[:–-]\s*\S)/.ignoresCase())
        let isLoud = line.count(where: \.isLetter) >= 5 && line == line.uppercased() && line.split(separator: " ").count > 1
        guard isKnown || isPart || isLoud || line.hasSuffix(":") else { return nil }
        // "Day 1: wait 5 min" is something to do.
        guard StepReader.waits(in: line).isEmpty, StepReader.temperature(in: line) == .none, StepReader.speed(in: line) == .none
        else { return nil }
        self.init(text: line, isMarkdown: false)
        isOnlyLoud = !isKnown && !isPart && !line.hasSuffix(":")
    }

    private init(text: String, isMarkdown: Bool) {
        self.text = text
        self.isMarkdown = isMarkdown
    }

    /// "Procedure" is a part of a protocol, not its name.
    var isKnown: Bool { Self.isKnown(text) }

    /// "Materials", "Reagents and equipment:", "What you need".
    var isMaterials: Bool {
        let words = Self.words(text)
        // "Buffer preparation" is something to do.
        guard !words.contains(where: { ["preparation", "prep", "prepare", "making", "make", "procedure", "method", "methods", "steps", "add"].contains($0) })
        else { return false }
        return words.contains { Self.materials.contains($0) } || text.contains(/^(?:what )?you(?:'ll| will)? need:?$/.ignoresCase())
    }

    private static let materials: Set<String> = [
        "materials", "reagents", "equipment", "supplies", "consumables", "ingredients", "solutions", "buffers", "chemicals",
    ]
    private static let parts: Set<String> = [
        "procedure", "protocol", "method", "methods", "steps", "instructions", "directions", "notes", "note", "overview",
        "introduction", "background", "summary", "tips", "troubleshooting", "references", "preparation",
    ]

    /// Only such words and what joins them, so "Solutions go in the rack" is a step.
    private static func isKnown(_ text: String) -> Bool {
        if text.contains(/^(?:what )?you(?:'ll| will)? need:?$/.ignoresCase()) { return true }
        let words = words(text)
        return !words.isEmpty && words.contains { materials.contains($0) || parts.contains($0) }
            && words.allSatisfy { materials.contains($0) || parts.contains($0) || ["and", "or", "required", "needed", "the"].contains($0) }
    }

    private static func words(_ text: String) -> [String] {
        text.lowercased().split { !$0.isLetter }.map(String.init)
    }
}
