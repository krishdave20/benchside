import Foundation
import Testing

@testable import Benchside

/// A restore that is cut off, at every step, and what is left afterwards.
@MainActor struct BackupRestorerTests {
    private struct PowerCut: Error {}
    private nonisolated static let everyStep = ItemFile.allCases.map(\.rawValue) + [TimerStore.name, "settings"]
    /// The Mac cuts off every step. On a phone each one writes megabytes and holds up the app for half
    /// a second, and the app was closed twice right after all of them, so there it is three.
    private nonisolated static var steps: [String] {
        #if targetEnvironment(macCatalyst)
        everyStep
        #else
        [everyStep[0], everyStep[everyStep.count / 2], everyStep[everyStep.count - 1]]
        #endif
    }

    private func phones() throws -> (phone: BackupPhone, mine: Backup, wanted: Backup) {
        let (phone, other) = (try BackupPhone(), try BackupPhone())
        defer { other.clear() }
        try phone.fill("Mine")
        try other.fill("Wanted")
        return (phone, try phone.read(), try other.read())
    }

    /// The step where it fails, once or for good.
    private func failing(at place: String, times: Int = 1) -> (String) throws -> Void {
        var left = times
        return { step in
            if step == place, left > 0 { left -= 1; throw PowerCut() }
        }
    }

    @Test func aRestoreKeepsACopyOfWhatWasThere() throws {
        let (phone, mine, wanted) = try phones()
        defer { phone.clear() }
        #expect(try phone.restorer.restore(wanted) == .restored)
        #expect(try phone.read() == wanted)
        #expect(!phone.restorer.isUnfinished)
        let copy = try #require(phone.restorer.copies.first)
        var kept = try Backup.open(Data(contentsOf: copy.url), version: BackupFixtures.version)
        kept.made = mine.made
        #expect(kept == mine)
        // Another restore adds a copy and leaves the first one alone.
        #expect(try phone.restorer.restore(mine) == .restored)
        #expect(try phone.read() == mine)
        #expect(phone.restorer.copies.count == 2 && phone.restorer.copies.contains { $0.url.lastPathComponent == copy.url.lastPathComponent })
        try phone.restorer.delete(phone.restorer.copies[0])
        #expect(phone.restorer.copies.count == 1)
    }

    @Test(arguments: steps) func ifAFileRefusesEverythingGoesBack(place: String) throws {
        let (phone, mine, wanted) = try phones()
        defer { phone.clear() }
        #expect(try phone.restorer.restore(wanted, step: failing(at: place)) == .unchanged)
        #expect(try phone.read() == mine)
        #expect(!phone.restorer.isUnfinished, "It must not start again by itself at the next launch.")
    }

    /// Here nothing can be written after the cut, like an app that is gone.
    @Test(arguments: steps) func aRestoreThatWasCutOffIsFinishedAtTheNextLaunch(place: String) throws {
        let (phone, mine, wanted) = try phones()
        defer { phone.clear() }
        #expect(throws: BackupRestorer.Stuck.self) {
            var isOff = false
            _ = try phone.restorer.restore(wanted) { step in
                isOff = isOff || step == place
                if isOff { throw PowerCut() }
            }
        }
        #expect(phone.restorer.isUnfinished)
        let copy = try #require(phone.restorer.copies.first)
        try phone.restorer.delete(copy)
        #expect(phone.restorer.copies == [copy], "The copy in use can't be deleted.")
        #expect(phone.restorer.copyInUse?.lastPathComponent == copy.url.lastPathComponent)

        #expect(try phone.restorer.finish() == .restored)
        #expect(try phone.read() == wanted)
        #expect(!phone.restorer.isUnfinished)
        #expect(try Backup.open(Data(contentsOf: copy.url), version: BackupFixtures.version).items == mine.items)
        #expect(try phone.restorer.finish() == .unchanged, "There is nothing left to finish.")
        #expect(try phone.read() == wanted)
    }

    @Test func afterACutTheOldThingsCanComeBackInstead() throws {
        let (phone, mine, wanted) = try phones()
        defer { phone.clear() }
        // The first file gets written, and nothing after it.
        #expect(throws: BackupRestorer.Stuck.self) {
            var written = 0
            _ = try phone.restorer.restore(wanted) { _ in
                written += 1
                if written > 1 { throw PowerCut() }
            }
        }
        #expect(try phone.read() != mine)
        #expect(try phone.restorer.putBack() == .unchanged)
        #expect(try phone.read() == mine)
        #expect(!phone.restorer.isUnfinished && phone.restorer.copies.count == 1)
    }

    @Test func withoutACopyNothingIsTouched() throws {
        let (phone, mine, wanted) = try phones()
        defer { phone.clear() }
        // A file where the folder should be, so nothing can be written there.
        try Data().write(to: phone.restorer.folder)
        #expect(try phone.restorer.restore(wanted) == .unchanged)
        #expect(try phone.read() == mine)
    }

    @Test func aDamagedFileUnderWayBringsTheOldThingsBack() throws {
        let (phone, mine, wanted) = try phones()
        defer { phone.clear() }
        #expect(throws: BackupRestorer.Stuck.self) { _ = try phone.restorer.restore(wanted) { _ in throw PowerCut() } }
        let files = try FileManager.default.contentsOfDirectory(at: phone.restorer.folder, includingPropertiesForKeys: nil)
        let pending = try #require(files.first { $0.lastPathComponent.hasPrefix("Restoring") })
        try Data("half".utf8).write(to: pending)
        #expect(try phone.restorer.finish() == .unchanged)
        #expect(try phone.read() == mine)
    }

    @Test func namesSortByDate() throws {
        let zone = try #require(TimeZone(identifier: "UTC"))
        #expect(BackupRestorer.name("Erlen", ProtocolFixtures.start, in: zone) == "Erlen 2026-05-09 06.13")
    }
}
