import Foundation
import Testing

@testable import Benchside

@MainActor @Suite struct ProtocolInboxTests {
    private func file(_ name: String, in folder: String) throws -> URL {
        let folder = FileManager.default.temporaryDirectory.appending(path: "\(UUID().uuidString)/\(folder)")
        try FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true)
        let url = folder.appending(path: name)
        try Data("Mix\nWait 5 min".utf8).write(to: url)
        return url
    }

    @Test func filesWaitTheirTurn() async throws {
        let inbox = ProtocolInbox()
        await inbox.receive(try file("One.txt", in: "Files"))
        await inbox.receive(try file("Two.md", in: "Files"))
        #expect(inbox.ready == nil)
        #expect(inbox.take() == nil)
        inbox.showNext()
        inbox.showNext()
        #expect(inbox.waiting.map(\.name) == ["Two"])
        let first = inbox.take()
        #expect(first?.name == "One")
        #expect(try first?.content.get().text == "Mix\nWait 5 min")
        inbox.showNext()
        #expect(inbox.take()?.name == "Two")
        #expect(inbox.waiting.isEmpty)
    }

    @Test func aFileThatCannotBeReadStillArrives() async {
        let inbox = ProtocolInbox()
        await inbox.receive(FileManager.default.temporaryDirectory.appending(path: "not-here.txt"))
        #expect(inbox.waiting.first?.content == .failure(.unreadable))
    }

    // On the Mac, the temporary folder is outside the home folder.
    #if os(iOS) && !targetEnvironment(macCatalyst)
    /// iOS leaves its copy in a folder called Inbox. Any other file is someone's own.
    @Test func onlyTheCopyFromTheShareSheetIsRemoved() throws {
        let copy = try file("One.txt", in: "Inbox")
        let own = try file("One.txt", in: "Files")
        _ = ProtocolInbox.read(copy)
        _ = ProtocolInbox.read(own)
        #expect(!FileManager.default.fileExists(atPath: copy.path))
        #expect(FileManager.default.fileExists(atPath: own.path))
    }
    #endif
}
