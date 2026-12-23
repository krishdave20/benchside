import Foundation
import Testing

@testable import Benchside

/// The protocols that ship in `Benchside/Resources/Starters`. A file the reader refuses is left out
/// of the app without a word, so this is where it gets noticed.
@Suite struct BundledStarterTests {
    /// Read from the source folder, so the test needs no copy step and sees what is about to ship.
    private static let folder = URL(filePath: #filePath)
        .deletingLastPathComponent().deletingLastPathComponent().deletingLastPathComponent()
        .appending(path: "Benchside/Resources/Starters")

    private static func files() throws -> [URL] {
        try FileManager.default.contentsOfDirectory(at: folder, includingPropertiesForKeys: nil)
            .filter { $0.lastPathComponent.hasSuffix(Starter.fileEnding) }
    }

    @Test func everyFileIsRead() throws {
        let files = try Self.files()
        #expect(!files.isEmpty)
        let loaded = Starter.load(from: files)
        #expect(loaded.refused.isEmpty, "Refused: \(loaded.refused)")
        #expect(loaded.starters.count == files.count)
    }

    @Test func everyFieldHasProtocols() throws {
        let starters = Starter.load(from: try Self.files()).starters
        for field in LabField.allCases {
            #expect(starters.contains { $0.fields.contains(field) }, "No starter for \(field)")
        }
    }

    @Test func namesAreUnique() throws {
        let starters = Starter.load(from: try Self.files()).starters
        #expect(Set(starters.map(\.id)).count == starters.count)
        #expect(Set(starters.map(\.content.name)).count == starters.count)
    }

    @Test func everyStarterHasASourceAndUsableSteps() throws {
        for starter in Starter.load(from: try Self.files()).starters {
            #expect(!starter.source.isEmpty, "\(starter.id) has no source")
            #expect(starter.version >= 1)
            #expect(starter.content.steps.count >= 2, "\(starter.id) has too few steps")
        }
    }

    /// The writing rules in CLAUDE.md and docs/COPY.md, for the text in the files.
    @Test func textFollowsTheWritingRules() throws {
        let banned = ["—", "–", "\u{2018}", "\u{2019}", "\u{201C}", "\u{201D}"]
        let words = [
            "powerful", "seamless", "revolutionary", "robust", "crucial", "leverage", "showcase",
            "underscore", "simply", "easily", "ensure", "comprehensive",
        ]
        for url in try Self.files() {
            let text = try String(contentsOf: url, encoding: .utf8)
            for mark in banned { #expect(!text.contains(mark), "\(url.lastPathComponent) has \(mark)") }
            let lowered = text.lowercased()
            for word in words { #expect(!lowered.contains(word), "\(url.lastPathComponent) has \(word)") }
        }
    }
}
