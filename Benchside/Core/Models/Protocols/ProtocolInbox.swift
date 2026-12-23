import Foundation
import Observation

/// Files sent to the app from the share sheet. One waits here until the screen is free, so it never
/// pushes aside something half typed.
@MainActor @Observable final class ProtocolInbox {
    struct Arrival: Identifiable, Hashable, Sendable {
        let id = UUID()
        /// The file's name without its ending.
        let name: String
        let content: Result<ProtocolTextFile.Opened, ProtocolTextFile.Problem>
    }

    private(set) var waiting: [Arrival] = []
    /// The one to show now. The screen that shows it takes it with `take`.
    private(set) var ready: Arrival?

    /// Reads the file away from the main thread, since a long PDF takes a moment.
    func receive(_ url: URL) async {
        guard url.isFileURL else { return }
        waiting.append(await Task.detached { Self.read(url) }.value)
    }

    /// Call when nothing else is on screen.
    func showNext() {
        guard ready == nil, !waiting.isEmpty else { return }
        ready = waiting.removeFirst()
    }

    func take() -> Arrival? {
        defer { ready = nil }
        return ready
    }

    nonisolated static func read(_ url: URL) -> Arrival {
        let name = url.deletingPathExtension().lastPathComponent
        defer { removeCopy(url) }
        do {
            return Arrival(name: name, content: .success(try ProtocolTextFile.open(url)))
        } catch {
            return Arrival(name: name, content: .failure(error))
        }
    }

    /// iOS hands over a copy, in a folder of this app called Inbox. Nothing else clears it. A file
    /// anywhere else belongs to someone, and stays.
    nonisolated private static func removeCopy(_ url: URL) {
        let folder = url.deletingLastPathComponent().standardizedFileURL.resolvingSymlinksInPath()
        let home = URL(filePath: NSHomeDirectory()).standardizedFileURL.resolvingSymlinksInPath()
        guard folder.lastPathComponent.hasSuffix("Inbox"), folder.path.hasPrefix(home.path + "/") else { return }
        try? FileManager.default.removeItem(at: url)
    }
}
