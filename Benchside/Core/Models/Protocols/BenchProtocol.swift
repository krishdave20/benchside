import Foundation

/// A saved protocol. The name avoids `protocol`, which is a Swift keyword.
struct BenchProtocol: Identifiable, Hashable, Codable, Sendable {
    let id: UUID
    private(set) var content: ProtocolContent
    /// Starts at 1 and goes up by 1 with each edit.
    private(set) var version: Int

    init(id: UUID = UUID(), _ content: ProtocolContent) throws {
        try content.check()
        self.id = id
        self.content = content
        version = 1
    }

    /// The only way to change a protocol. Everything changed in one call is one edit, so one
    /// new version. If the result is not valid, nothing changes. Returns false, and keeps the
    /// version, if the edit made no difference.
    @discardableResult
    mutating func edit(_ change: (inout ProtocolContent) throws -> Void) throws -> Bool {
        var edited = content
        try change(&edited)
        guard edited != content else { return false }
        try edited.check()
        content = edited
        version += 1
        return true
    }

    /// A separate protocol with the same content, at version 1.
    func copy(named name: String) throws -> BenchProtocol {
        var copied = content
        copied.name = name
        return try BenchProtocol(copied)
    }
}
