import Foundation
import Lexicon

@testable import Benchside

enum BookFixture {
    static func lexicon() throws -> LabLexicon { try LabLexicon.bundled() }

    static func data() throws -> Data {
        if let url = Bundle.main.url(forResource: Reference.fileName, withExtension: "json") { return try Data(contentsOf: url) }
        // Run on a Mac without the app, the file is read from the project.
        let project = URL(filePath: #filePath).resolvingSymlinksInPath()
            .deletingLastPathComponent().deletingLastPathComponent().deletingLastPathComponent()
        return try Data(contentsOf: project.appending(path: "Benchside/Resources/Reference/reference.json"))
    }

    static func book() throws -> Reference { try Reference(file: data(), lexicon: lexicon()) }

    /// The book with one thing changed in its file.
    static func book(changing old: String, to new: String) throws -> Reference {
        let text = String(decoding: try data(), as: UTF8.self)
        precondition(text.contains(old))
        return try Reference(file: Data(text.replacingOccurrences(of: old, with: new).utf8), lexicon: lexicon())
    }
}
