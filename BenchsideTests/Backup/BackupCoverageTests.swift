import Foundation
import Testing

@testable import Benchside

/// These fail if something new is saved and the backup does not know about it.
///
/// A new `ItemFile` is backed up by itself, but it does not compile until `ItemFile.canRead` and
/// `BackupFixtures.items` say what is in it. The tests here are for everything else.
struct BackupCoverageTests {
    private static let project = URL(filePath: #filePath).resolvingSymlinksInPath()
        .deletingLastPathComponent().deletingLastPathComponent().deletingLastPathComponent()
    private static let hasSource = FileManager.default.fileExists(atPath: project.appending(path: "Benchside/App/ErlenApp.swift").path)
    private static let isInApp = Bundle.main.bundleIdentifier == "dev.benchside.Benchside"

    /// The app's code, without the backup itself and the vocabulary, which saves nothing.
    private static func source() throws -> [(name: String, text: String)] {
        let files = FileManager.default.enumerator(at: project.appending(path: "Benchside"), includingPropertiesForKeys: nil)
        let swift = (files?.compactMap { $0 as? URL } ?? []).filter {
            $0.pathExtension == "swift" && !$0.path.contains("/Lexicon/") && !$0.path.contains("/Storage/Backup/")
        }
        return try swift.map { ($0.lastPathComponent, try String(contentsOf: $0, encoding: .utf8)) }
    }

    /// The names in the settings store. A name made of parts counts up to the first part that varies.
    private static func names(in text: String) -> [String] {
        let patterns = [
            /static let \w*[kK]ey(?:: String)? = "([^"\\]+)/,
            /func key\([^)]*\) -> String \{ "([^"\\]+)/,
            /AppStorage\((?:wrappedValue: [^,]+, )?"([^"\\]+)/,
            /forKey: "([^"\\]+)/,
        ]
        return patterns.flatMap { text.matches(of: $0).map { String($0.output.1) } }
    }

    /// Reads the code, so it runs on a Mac or in the simulator. A phone has no code to read.
    @Test(.enabled(if: hasSource)) func everySettingIsBackedUpOrLeftOutOnPurpose() throws {
        let source = try Self.source()
        #expect(source.count > 200)
        var found: Set<String> = []
        for (file, text) in source {
            for name in Self.names(in: text) {
                found.insert(name)
                #expect(SavedSettings.isKnown(name), "\(file) saves \"\(name)\". Add it to SavedSettings.")
            }
            // A name kept in a constant is only found above if the constant is called something with "key".
            for line in text.split(separator: "\n") where line.contains("AppStorage(") || line.lowercased().contains("defaults") {
                for match in line.matches(of: /(?:AppStorage\(|forKey: )([A-Za-z][\w.]*)/) where !match.output.1.hasPrefix("wrappedValue") {
                    let constant = match.output.1.split(separator: ".").last ?? ""
                    #expect(constant.lowercased().hasSuffix("key") || constant == "key" || constant == "storageName", "\(file): \(line)")
                }
            }
        }
        // The other way round, so the list has no leftovers and the search above really finds things.
        for name in SavedSettings.backedUp.union(SavedSettings.leftOut) { #expect(found.contains(name), "Nothing saves \"\(name)\" any more.") }
        for family in SavedSettings.backedUpFamilies { #expect(found.contains(family), "\(family)") }
    }

    @Test(.enabled(if: hasSource)) func nothingElseWritesFiles() throws {
        let allowed: [String: Set<String>] = [
            "@Model ": ["ItemStore.swift", "TimerStore.swift"],
            "ModelContainer(": ["ItemStore.swift", "TimerStore.swift"],
            "ModelConfiguration(": ["ItemStore.swift", "TimerStore.swift"],
            // Only for playing a sample.
            "UserDefaults(suiteName": ["VoiceStep.swift"],
            "applicationSupportDirectory": [], "documentDirectory": [], "documentsDirectory": [], "libraryDirectory": [],
            "cachesDirectory": [], "NSHomeDirectory": ["ProtocolInbox.swift"], // A short sound, and a protocol on its way to the share sheet. Both go in the temporary folder.
            ".write(to": ["LittleSounds.swift", "SharedProtocol.swift"], "createFile(": [], "createDirectory(": ["SharedProtocol.swift"],
            "FileHandle(": ["ProtocolTextFile.swift"], "SecItemAdd": [], "NSUbiquitousKeyValueStore": [], "containerURL(": [], ".modelContainer(": [],
        ]
        for (file, text) in try Self.source() {
            for (sign, files) in allowed where text.contains(sign) {
                #expect(files.contains(file), "\(file) uses \(sign). If it saves something, BackupStores has to know.")
            }
        }
    }

    /// The app has started by the time this runs, so all its files are there.
    @Test(.enabled(if: isInApp)) func everyFileOnThePhoneIsKnown() throws {
        let stores = ItemFile.allCases.map(\.rawValue) + [TimerStore.name]
        let known = Set(stores.flatMap { ["\($0).store", "\($0).store-shm", "\($0).store-wal"] } + ["Before restore"])
        // None while everything is kept in memory, as for pictures.
        let files = (try? FileManager.default.contentsOfDirectory(atPath: URL.applicationSupportDirectory.path)) ?? []
        for file in files where !file.hasPrefix(".") { #expect(known.contains(file), "\(file) is not in a backup.") }
        // iOS puts files from the share sheet in Inbox.
        let documents = (try? FileManager.default.contentsOfDirectory(atPath: URL.documentsDirectory.path)) ?? []
        for file in documents where !file.hasPrefix(".") { #expect(file == "Inbox", "\(file) is not in a backup.") }
    }

    @Test func everyKindOfThingHasAName() {
        for name in ItemFile.allCases.map(\.rawValue) + [TimerStore.name] { #expect(Copy.lookup("backup.part.\(name)") != nil, "\(name)") }
    }
}
