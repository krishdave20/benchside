import Foundation

/// Reads the text out of a text or Markdown file.
enum ProtocolTextFile {
    enum Problem: Error, Hashable { case tooLarge, notText, unreadable }

    /// Far more than any protocol, and small enough to never stall the app.
    static let mostBytes = 1_000_000

    static func read(_ url: URL) throws(Problem) -> String {
        // A file from outside the app opens only between these two calls.
        let isScoped = url.startAccessingSecurityScopedResource()
        defer { if isScoped { url.stopAccessingSecurityScopedResource() } }
        guard let file = try? FileHandle(forReadingFrom: url) else { throw .unreadable }
        defer { try? file.close() }
        // One byte too many is enough to know, without reading all of a huge file.
        let data: Data
        do {
            // Nil means the file is empty.
            data = try file.read(upToCount: mostBytes + 1) ?? Data()
        } catch {
            throw .unreadable
        }
        guard data.count <= mostBytes else { throw .tooLarge }
        return try text(data)
    }

    /// Only encodings that can be told for sure. A wrong one turns µ into something else.
    static func text(_ data: Data) throws(Problem) -> String {
        let isUTF16 = data.starts(with: [0xFF, 0xFE]) || data.starts(with: [0xFE, 0xFF])
        guard let text = String(data: data, encoding: isUTF16 ? .utf16 : .utf8), !text.contains("\0") else {
            throw .notText
        }
        return text.hasPrefix("\u{FEFF}") ? String(text.dropFirst()) : text
    }
}
