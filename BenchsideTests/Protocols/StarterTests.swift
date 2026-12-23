import Foundation
import Testing

@testable import Benchside

/// All about tea. Starters with real content are never made up in tests.
enum StarterFixtures {
    static func file(
        name: String = "Tea", source: String? = #""The kettle's manual""#, version: String? = "1",
        fields: String? = #"["teachingLab"]"#, steps: String = #"[{"name": "Boil the kettle"}, {"name": "Pour"}]"#
    ) -> Data {
        let extras = [("source", source), ("version", version), ("fields", fields)]
            .compactMap { name, value in value.map { "\"\(name)\": \($0), " } }.joined()
        return Data(#"{"format": "erlen-protocol", "formatVersion": 1, "name": "\#(name)", \#(extras)"steps": \#(steps)}"#.utf8)
    }

    static func starter(_ id: String = "tea", name: String = "Tea", fields: String = #"["teachingLab"]"#) throws -> Starter {
        try Starter(id: id, file: file(name: name, fields: fields))
    }
}

@Suite struct StarterTests {
    private typealias F = StarterFixtures

    private func error(_ data: Data) -> ProtocolFile.ReadError? {
        do {
            _ = try Starter(id: "tea", file: data)
            return nil
        } catch {
            return error as? ProtocolFile.ReadError
        }
    }

    @Test func aStarterReads() throws {
        let starter = try F.starter(fields: #"["teachingLab", "plantBiology"]"#)
        #expect(starter.source == "The kettle's manual")
        #expect(starter.version == 1)
        #expect(starter.fields == [.teachingLab, .plantBiology])
        #expect(starter.content.steps.map(\.name) == ["Boil the kettle", "Pour"])
    }

    @Test func aFileWithoutASourceIsRefused() {
        #expect(error(F.file(source: nil)) == .init(place: "source", problem: .missing))
        #expect(error(F.file(source: #"" ""#)) == .init(place: "source", problem: .blank))
        #expect(error(F.file(source: "4")) == .init(place: "source", problem: .wrongKind(expected: .text)))
    }

    @Test func aVersionAndFieldsAreNeeded() {
        #expect(error(F.file(version: nil)) == .init(place: "version", problem: .missing))
        #expect(error(F.file(version: "0")) == .init(place: "version", problem: .notPositive))
        #expect(error(F.file(fields: nil)) == .init(place: "fields", problem: .missing))
        #expect(error(F.file(fields: "[]")) == .init(place: "fields", problem: .blank))
        #expect(error(F.file(fields: #"[" "]"#)) == .init(place: "fields", problem: .blank))
        #expect(error(F.file(fields: #""teachingLab""#)) == .init(place: "fields", problem: .wrongKind(expected: .list)))
        #expect(error(F.file(fields: #"["teachinglab"]"#)) == .init(place: "fields", problem: .unknownChoice("teachinglab")))
        #expect(error(F.file(steps: "[]")) == .init(place: "steps", problem: .blank))
    }

    @Test func anOrdinaryFileStillCannotHaveTheseFields() {
        #expect(throws: ProtocolFile.ReadError(place: "fields", problem: .unknownField)) { try ProtocolFile.read(F.file()) }
    }

    @Test func aBadFileIsNamedAndTheRestStillLoad() throws {
        let folder = FileManager.default.temporaryDirectory.appending(path: UUID().uuidString)
        try FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true)
        defer { try? FileManager.default.removeItem(at: folder) }
        try F.file(name: "Tea").write(to: folder.appending(path: "tea.starter.json"))
        try F.file(name: "Cocoa").write(to: folder.appending(path: "cocoa.starter.json"))
        try F.file(source: nil).write(to: folder.appending(path: "rumor.starter.json"))
        try Data("{}".utf8).write(to: folder.appending(path: "other.json"))
        let loaded = Starter.load(from: try FileManager.default.contentsOfDirectory(at: folder, includingPropertiesForKeys: nil))
        #expect(loaded.starters.map(\.id) == ["cocoa", "tea"])
        #expect(Array(loaded.refused.keys) == ["rumor"])
    }

    /// Every file that ships has to read. Runs in the app, where the files are.
    @Test func everyBundledStarterReads() {
        let urls = Bundle.main.urls(forResourcesWithExtension: "json", subdirectory: nil) ?? []
        #expect(Starter.load(from: urls).refused == [:])
    }
}
