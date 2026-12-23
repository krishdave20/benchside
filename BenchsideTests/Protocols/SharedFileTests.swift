import Foundation
import Testing

@testable import Benchside

@Suite struct SharedFileTests {
    private func open(_ data: Data, as name: String) throws -> ProtocolTextFile.Opened {
        let folder = FileManager.default.temporaryDirectory.appending(path: UUID().uuidString)
        try FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true)
        defer { try? FileManager.default.removeItem(at: folder) }
        let url = folder.appending(path: name)
        try data.write(to: url)
        return try ProtocolTextFile.open(url)
    }

    private let tea = ProtocolContent(
        name: "Tea", notes: "For two.", materials: [Material(name: "Leaves")],
        steps: [ProtocolStep(name: "Pour", notes: "Slowly."), ProtocolStep(name: "Steep", timer: .single(TimeSpan(4, .minutes)))])

    @Test(arguments: ["Tea.erlenprotocol", "Tea.ERLENPROTOCOL", "Tea.txt", "Tea.json"])
    func aSentProtocolComesBackWhole(name: String) throws {
        let opened = try open(ProtocolFile.write(BenchProtocol(tea)), as: name)
        let content = try #require(opened.shared)
        #expect(opened.text.isEmpty)
        #expect(content.name == tea.name && content.notes == tea.notes)
        #expect(content.materials.map(\.name) == ["Leaves"])
        #expect(content.steps.map(\.name) == ["Pour", "Steep"] && content.steps.map(\.notes) == ["Slowly.", ""])
        #expect(content.steps[1].timer == tea.steps[1].timer)
        // New IDs, so it can never stand in for a protocol that is here already.
        #expect(Set(content.steps.map(\.id)).isDisjoint(with: tea.steps.map(\.id)))
    }

    @Test func aBadFileSaysWhere() {
        let text = #"{"format": "erlen-protocol", "formatVersion": 1, "name": "Tea", "steps": [{"name": "Steep", "timer": "5"}]}"#
        #expect(throws: ProtocolTextFile.Problem.protocolFile(.init(place: "step 1, timer", problem: .noUnit("5")))) {
            try open(Data(text.utf8), as: "Tea.erlenprotocol")
        }
        #expect(throws: ProtocolTextFile.Problem.protocolFile(.init(problem: .notJSON))) {
            try open(Data("not a file".utf8), as: "Tea.erlenprotocol")
        }
    }

    @Test func otherTextIsStillText() throws {
        #expect(try open(Data("Boil\nPour".utf8), as: "Tea.txt").shared == nil)
        #expect(try open(Data("{ a note } about \"erlen\"".utf8), as: "Tea.txt").text.hasPrefix("{ a note"))
        #expect(try open(Data("Written as \"erlen-protocol\"".utf8), as: "Tea.txt").shared == nil)
    }

    @Test(arguments: [
        ("Tea", "Tea"), ("Tea/coffee: 1", "Tea-coffee- 1"), ("../up", "-up"), ("...", "Protocol"), (" ", "Protocol"), ("a\nb", "a-b"),
    ])
    func theFileNameIsSafe(name: String, expected: String) {
        #expect(ProtocolFile.fileName(for: name) == expected + ".erlenprotocol")
    }

    @Test func aLongNameIsCut() {
        #expect(ProtocolFile.fileName(for: String(repeating: "a", count: 500)).count < 100)
    }
}
