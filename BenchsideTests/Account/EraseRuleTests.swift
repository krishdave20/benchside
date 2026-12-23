import Foundation
import SwiftData
import Testing

@testable import Benchside

/// These fail if something new is saved and nobody decided what deleting the account does with it.
///
/// `BackupCoverageTests` reads the code and makes sure that every setting is in `SavedSettings`. So a
/// setting that is known there and has no rule here is one that nobody thought about.
@MainActor struct EraseRuleTests {
    @Test func everySettingHasOneRule() {
        for name in SavedSettings.backedUp.union(SavedSettings.leftOut) {
            #expect(EraseRule.rule(for: name) != nil, "Decide in EraseRule what deleting the account does with \"\(name)\".")
        }
        for family in SavedSettings.backedUpFamilies { #expect(EraseRule.families[family] != nil, "\(family)") }
        let all = EraseRule.settings.values.flatMap { $0 }
        #expect(all.count == Set(all).count, "A name with two rules.")
        for name in all { #expect(SavedSettings.isKnown(name), "Nothing saves \"\(name)\" any more.") }
    }

    /// With everything filled in, picks one thing and looks at what is left, in the files and in the
    /// settings. Nil picks nothing.
    @Test(arguments: [nil] + AccountEraser.Extra.allCases.map(Optional.some))
    func whatGoesIsWhatTheRulesSay(extra: AccountEraser.Extra?) throws {
        let phone = try BackupPhone()
        defer { phone.clear() }
        try phone.fill("Ada")
        try phone.addFinishedRun()
        let eraser = try phone.eraser()
        let gone = Set([EraseRule.always] + (extra.map { [.with($0)] } ?? []))
        #expect(eraser.delete(alongWith: extra.map { [$0] } ?? []))

        for name in try BackupFixtures.settings("Ada").keys {
            let rule = try #require(EraseRule.rule(for: name))
            #expect((phone.defaults.object(forKey: name) == nil) == gone.contains(rule), "\(name)")
        }
        #expect(ProfileKeeper(defaults: phone.defaults).profile == Profile())
        for file in ItemFile.allCases {
            // Opening the app drops an answer or a draft whose note or session is gone, as these are.
            if [.noteMarks, .methods].contains(file), !gone.contains(EraseRule.rule(for: file)) { continue }
            let left = try phone.count(in: file)
            // The run under way is the one that stays.
            let expected = file == .runs ? 1 : 0
            if gone.contains(EraseRule.rule(for: file)) { #expect(left == expected, "\(file)") } else { #expect(left > expected, "\(file)") }
        }
        if let extra { #expect(eraser.count(extra) == 0) }
    }

    @Test func whatIsOnScreenGoesToo() throws {
        let phone = try BackupPhone()
        defer { phone.clear() }
        try phone.fill("Ada")
        let eraser = try phone.eraser()
        let (day, leaving, thaw) = (try #require(eraser.day), try #require(eraser.leaving), try #require(eraser.thaw))
        #expect(day.plan.leave != nil && !thaw.list.items.isEmpty)
        leaving.change { _ = $0.add("Lights") }
        #expect(eraser.count(.plans) > 1)
        #expect(eraser.delete(alongWith: [.plans]))
        #expect(day.plan.leave == nil && thaw.list == ThawList() && thaw.reminder == nil && leaving.list.items.isEmpty)
        #expect(eraser.reminders?.list == ReminderList())
        // A later change does not bring the old ones back.
        day.change { $0.lunch = nil }
        #expect(DayBook(library: eraser.protocols, desk: try #require(eraser.desk), board: TimerBoard(alerts: NoAlerts(), store: nil), defaults: phone.defaults).plan.leave == nil)
    }
}

private extension BackupPhone {
    func store<Item: Codable & Identifiable & Sendable>(_ file: ItemFile) throws -> ItemStore<Item> where Item.ID == UUID {
        ItemStore(container: try file.container(in: folder))
    }

    func count(in file: ItemFile) throws -> Int {
        try ModelContext(file.container(in: folder)).fetchCount(FetchDescriptor<StoredItem>())
    }

    func addFinishedRun() throws {
        var run = try ProtocolFixtures.run(["Pour"])
        try run.end(at: ProtocolFixtures.at(60))
        let store: ItemStore<FollowedRun> = try store(.runs)
        try store.save(FollowedRun(run: run))
    }

    /// The real parts of the app over this phone's files.
    func eraser() throws -> AccountEraser {
        let log = SessionLog(sessions: try store(.sessions), notes: try store(.notes))
        let library = ItemKeeper<SavedProtocol>(store: try store(.protocols))
        let shelf = ItemKeeper<Stock>(store: try store(.stocks))
        let board = TimerBoard(alerts: NoAlerts(), store: nil)
        let desk = ProtocolDesk(runs: try store(.runs), library: library, timers: board, log: log)
        let week = MyWeek(
            log: log, marks: try store(.noteMarks), meetings: try store(.meetings), drafts: try store(.methods), defaults: defaults)
        let day = DayBook(library: library, desk: desk, board: board, defaults: defaults)
        return AccountEraser(
            keeper: ProfileKeeper(defaults: defaults), shelf: shelf,
            places: LocationBook(keeper: ItemKeeper(store: try store(.locations)), holders: [shelf]), log: log,
            protocols: library, week: week, calendar: CalendarBook(reader: FakeCalendars(), week: week, defaults: defaults),
            topics: TopicBook(keeper: ItemKeeper(store: try store(.topics)), log: log),
            lab: LabThings(kits: try store(.kits), low: try store(.low), recipes: try store(.recipes)), desk: desk, day: day,
            leaving: LeavingBook(defaults: defaults), thaw: ThawBook(book: day, alerts: NoAlerts(), defaults: defaults),
            reminders: ReminderBook(alerts: NoAlerts(), defaults: defaults),
            sheets: .init(
                pipettes: ItemKeeper(store: try store(.pipettes)), tubes: ItemKeeper(store: try store(.tubes)),
                mixes: ItemKeeper(store: try store(.mixes)), plates: ItemKeeper(store: try store(.plates))),
            fun: Extras(defaults: defaults), defaults: defaults)
    }
}
