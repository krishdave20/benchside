import Foundation

/// Puts back together the sentences that a page broke into lines. Only line breaks change: every
/// letter and number stays, and in the same order.
enum WrappedLines {
    /// For text from a PDF, where every line ends at the edge of the page.
    static func joinPage(_ text: String) -> String {
        let lines = text.components(separatedBy: .newlines)
        return joined(lines, width: width(of: lines))
    }

    /// For typed or pasted text, where most lines end because someone ended them. The length of a
    /// line only says something if many lines are cut off at the same place.
    static func joinPaste(_ text: String) -> String {
        let lines = text.components(separatedBy: .newlines)
        let width = width(of: lines).flatMap { width in
            width <= 110 && lines.count(where: { Double($0.trimmed.count) > Double(width) * 0.8 }) >= 3 ? width : nil
        }
        return joined(lines, width: width)
    }

    static func joined(_ lines: [String], width: Int?) -> String {
        var result: [String] = []
        // The length of the last line as it was on the page, since joining makes it longer.
        var lastLength = 0
        var lastNumber = 0
        for line in lines {
            let text = line.trimmed
            if let last = result.last, !last.isBlank, !text.isEmpty,
                continues(last, length: lastLength, with: text, width: width, lastNumber: lastNumber) {
                result[result.count - 1] = join(last, text)
            } else {
                result.append(line)
                if let number = text.firstMatch(of: /^(\d{1,3})[.)](?:\s|$)/).flatMap({ Int($0.1) }) { lastNumber = number }
            }
            lastLength = text.count
        }
        return result.joined(separator: "\n")
    }

    /// How long a full line is, or nil if the lines are too short to tell.
    static func width(of lines: [String]) -> Int? {
        let lengths = lines.map(\.trimmed.count).filter { $0 > 0 }.sorted()
        // Not the very longest, which may be one odd line.
        guard !lengths.isEmpty else { return nil }
        let width = lengths[(lengths.count - 1) * 19 / 20]
        return width >= 40 ? width : nil
    }

    // MARK: Rules

    private static func continues(_ last: String, length: Int, with next: String, width: Int?, lastNumber: Int) -> Bool {
        let end = last.trimmed
        if end.contains("\t") || next.contains("\t") || end.hasPrefix("|") || end.hasPrefix("#") || next.hasPrefix("#") { return false }
        let isDangling = dangles(end, before: next)
        if let marker = next.firstMatch(of: /^(\d{1,3})[.)](?:\s|$)/).flatMap({ Int($0.1) }) {
            // "incubate at", then "37. Mix": a number that is not the next in the list ends a sentence.
            return isDangling && marker != lastNumber + 1 && marker != 1
        }
        if next.contains(/^(?:[-*+•◦▪‣·]|\(?[a-z][.)]|\(?[ivx]{1,4}[.)]|[Ss]tep\s+\d{1,3}[.):]|\d{1,2}(?:\.\d{1,2})+\s+[A-Z])(?:\s|$|\w)/) { return false }
        // "Mix with", then "E. coli": the name of a species, unless the line above was complete.
        if !isDangling, next.contains(/^\(?[A-Z][.)](?:\s|$)/) { return false }
        // The marker was on a line of its own.
        if end.contains(/^(?:[-*+•◦▪‣·]|\d{1,3}[.)]|\(?[A-Za-z][.)]|\(?[ivx]{1,4}[.)]|[Ss]tep\s+\d{1,3}[.):])$/) { return true }
        if isDangling { return true }
        guard !end.contains(/[.:;!?]["')\]]?$/) else { return false }
        // Under a numbered step, a line that starts small goes on with the step.
        if end.contains(/^\d{1,3}[.)]\s/), next.first?.isLowercase == true { return true }
        guard let width else { return false }
        // If the next word had fitted, someone ended the line there on purpose. Letters differ
        // in width, so this leaves some room.
        let word = next.prefix { !$0.isWhitespace }.count
        return Double(length + 1 + word) > Double(width) * 0.85
    }

    /// True if a sentence cannot stop here.
    private static func dangles(_ end: String, before next: String) -> Bool {
        if end.contains(/\w-$|\d\s*[–−×]$|[\/(\u{AD}]$/) { return true }
        if end.hasSuffix(","), next.first?.isUppercase == false { return true }
        return end.contains(
            /\s(?:a|an|the|and|or|of|for|to|at|in|with|from|by|per|than|into|onto|until|then|every|about|approx\.?|\d+\s*x)$/.ignoresCase())
            // "Set to A" and "vitamin A" can end a line. A small "a" cannot.
            && !end.hasSuffix(" A")
    }

    private static func join(_ last: String, _ next: String) -> String {
        var end = last
        while end.last?.isWhitespace == true { end.removeLast() }
        // A soft hyphen is only there to break the word.
        if end.hasSuffix("\u{AD}") { return end.dropLast() + next }
        // The hyphen stays, since "ice-cold" and "5-10" need theirs.
        if end.contains(/\w[-–−]$|[\/(]$/) { return end + next }
        return end + " " + next
    }
}
