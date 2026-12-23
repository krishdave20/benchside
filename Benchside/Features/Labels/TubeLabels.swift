import Foundation

/// Labels to copy onto caps: a name and a run of numbers. No views, so tests reach it.
struct TubeLabels: Equatable {
    enum Problem: String, Error, CaseIterable { case unreadable, backwards, tooMany }

    /// A cap has little room and a rack holds 96, so a longer list is more likely a slip.
    static let most = 200

    var name = ""
    var first = "1"
    var last = ""

    /// Empty until the last number is filled in. Nothing is wrong before that.
    func labels(locale: Locale = .autoupdatingCurrent) throws -> [String] {
        guard !last.isBlank else { return [] }
        guard let from = NumberEntry.count(first, locale: locale), let to = NumberEntry.count(last, locale: locale), from >= 0
        else { throw Problem.unreadable }
        guard from <= to else { throw Problem.backwards }
        guard to - from < Self.most else { throw Problem.tooMany }
        return (from...to).map { [name.nilIfBlank, String($0)].compactMap(\.self).joined(separator: " ") }
    }
}
