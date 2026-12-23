import Foundation
import Testing

@testable import Benchside

@Suite struct ProtocolTextFileTests {
    private func file(_ data: Data) throws -> URL {
        let url = FileManager.default.temporaryDirectory.appending(path: "\(UUID().uuidString).md")
        try data.write(to: url)
        return url
    }

    @Test func readsTextWithAndWithoutAMark() throws {
        #expect(try ProtocolTextFile.text(Data("Add 5 µL".utf8)) == "Add 5 µL")
        #expect(try ProtocolTextFile.text(Data([0xEF, 0xBB, 0xBF] + "Add 5 µL".utf8)) == "Add 5 µL")
        #expect(try ProtocolTextFile.text(#require("Add 5 µL".data(using: .utf16))) == "Add 5 µL")
    }

    /// In an old Windows file µ is one byte that is not valid UTF-8. Guessing could change it.
    @Test func anUnknownEncodingIsRefused() throws {
        let old = try #require("Add 5 µL".data(using: .windowsCP1252))
        #expect(throws: ProtocolTextFile.Problem.notText) { try ProtocolTextFile.text(old) }
        #expect(throws: ProtocolTextFile.Problem.notText) { try ProtocolTextFile.text(Data([0x50, 0x4B, 0, 0])) }
    }

    @Test func readsAFile() throws {
        #expect(try ProtocolTextFile.read(file(Data("Step A".utf8))) == "Step A")
        #expect(try ProtocolTextFile.read(file(Data())) == "")
        let large = try file(Data(count: ProtocolTextFile.mostBytes + 1))
        #expect(throws: ProtocolTextFile.Problem.tooLarge) { try ProtocolTextFile.read(large) }
        let missing = FileManager.default.temporaryDirectory.appending(path: "not-here.md")
        #expect(throws: ProtocolTextFile.Problem.unreadable) { try ProtocolTextFile.read(missing) }
    }
}
