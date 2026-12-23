import Foundation

/// Puts a backup back in a way that can be cut off at any moment, by a crash or a flat battery.
///
/// 1. What is on the phone now goes into a copy of its own, which stays until the person deletes it.
/// 2. The backup is written next to it. From here on, the restore will be finished.
/// 3. The app's files are changed one by one.
/// 4. The file from step 2 is removed. While it is there, the next launch does step 3 again.
///
/// If a file can't be written, the copy from step 1 goes back instead.
@MainActor struct BackupRestorer {
    enum Outcome: Equatable {
        case restored
        /// It didn't work, and everything is as it was before.
        case unchanged
    }

    /// Neither the backup nor the copy could be written. Nobody may add anything until one of them is,
    /// because the next try would replace it.
    struct Stuck: Error {}

    /// What was on the phone before a restore.
    struct Copy: Identifiable, Hashable {
        let url: URL
        let made: Date
        var id: URL { url }
    }

    nonisolated static let ending = "erlenbackup"
    private static let restoring = "Restoring over "

    var stores: BackupStores
    /// For the copies, and for a restore that is under way.
    let folder: URL
    /// Of this app.
    let version: String

    /// The app's own files, in the folder where iOS lets an app keep things.
    static func standard(version: String) -> BackupRestorer {
        BackupRestorer(
            stores: BackupStores(), folder: .applicationSupportDirectory.appending(path: "Before restore"), version: version)
    }

    // MARK: Restoring

    /// True if the last restore was cut off.
    var isUnfinished: Bool { pending != nil }

    func restore(_ backup: Backup, now: Date = .now, step: (String) throws -> Void = { _ in }) throws(Stuck) -> Outcome {
        do {
            let file = try backup.file()
            try FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true)
            let copy = freeCopy(now)
            try write(try stores.read(version: version, now: now).file(), to: copy)
            try write(file, to: folder.appending(path: Self.restoring + copy.lastPathComponent))
        } catch {
            // None of the app's files has been touched yet, and a restore that failed here must not go on
            // at the next launch.
            if let pending, (try? FileManager.default.removeItem(at: pending)) == nil { throw Stuck() }
            return .unchanged
        }
        return try finish(step: step)
    }

    /// Does the rest of a restore that was started. Call at launch, before anything else opens the files.
    func finish(step: (String) throws -> Void = { _ in }) throws(Stuck) -> Outcome {
        guard let pending else { return .unchanged }
        do {
            try stores.write(try open(pending), step: step)
            try FileManager.default.removeItem(at: pending)
            return .restored
        } catch {
            return try putBack(step: step)
        }
    }

    /// Gives up on the restore and brings back what was there before it.
    func putBack(step: (String) throws -> Void = { _ in }) throws(Stuck) -> Outcome {
        guard let pending else { return .unchanged }
        do {
            try stores.write(try open(before(pending)), step: step)
            try FileManager.default.removeItem(at: pending)
            return .unchanged
        } catch {
            throw Stuck()
        }
    }

    /// What was there before the restore under way, to save somewhere else if all else fails.
    var copyInUse: URL? { pending.map(before) }

    // MARK: The copies

    /// Newest first. Nothing in the app deletes one unless the person asks.
    var copies: [Copy] {
        files.filter { !$0.lastPathComponent.hasPrefix(Self.restoring) }
            .map { Copy(url: $0, made: (try? $0.resourceValues(forKeys: [.creationDateKey]))?.creationDate ?? .distantPast) }
            .sorted { ($0.made, $0.url.lastPathComponent) > ($1.made, $1.url.lastPathComponent) }
    }

    /// The one a restore still needs is kept.
    func delete(_ copy: Copy) throws {
        guard copy.url.lastPathComponent != copyInUse?.lastPathComponent else { return }
        try FileManager.default.removeItem(at: copy.url)
    }

    // MARK: Files

    private var files: [URL] {
        ((try? FileManager.default.contentsOfDirectory(at: folder, includingPropertiesForKeys: [.creationDateKey])) ?? [])
            .filter { $0.pathExtension == Self.ending }
    }

    private var pending: URL? { files.first { $0.lastPathComponent.hasPrefix(Self.restoring) } }

    /// The name of the file under way ends in the name of its copy, so the two can't be mixed up.
    private func before(_ pending: URL) -> URL {
        folder.appending(path: String(pending.lastPathComponent.dropFirst(Self.restoring.count)))
    }

    private func open(_ url: URL) throws -> Backup { try Backup.open(Data(contentsOf: url), version: version) }

    /// Reads it back, because this file may soon be the only one.
    private func write(_ file: Data, to url: URL) throws {
        try file.write(to: url, options: .atomic)
        guard try Data(contentsOf: url) == file else { throw CocoaError(.fileWriteUnknown) }
    }

    private func freeCopy(_ now: Date) -> URL {
        let name = Self.name("Before restore", now)
        var count = 1
        var url = folder.appending(path: "\(name).\(Self.ending)")
        while FileManager.default.fileExists(atPath: url.path) {
            count += 1
            url = folder.appending(path: "\(name) \(count).\(Self.ending)")
        }
        return url
    }

    /// Such as "Erlen 2026-12-23 15.04". No colons, because some computers refuse them in names.
    nonisolated static func name(_ words: String, _ date: Date, in zone: TimeZone = .current) -> String {
        let format = DateFormatter()
        format.locale = Locale(identifier: "en_US_POSIX")
        format.timeZone = zone
        format.dateFormat = "yyyy-MM-dd HH.mm"
        return "\(words) \(format.string(from: date))"
    }
}
