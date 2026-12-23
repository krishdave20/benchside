import Foundation
import Lexicon
import Testing

@testable import Benchside

private enum GuideFixtures {
    static func row(_ field: String, _ name: String, _ purpose: String = "Something warm", _ source: String = "Aunt May") -> [String: String] {
        ["field": field, "name": name, "purpose": purpose, "source": source]
    }

    static func guide(_ rows: [[String: String]]) throws -> ProtocolGuide {
        try ProtocolGuide(file: JSONSerialization.data(withJSONObject: rows))
    }

    static func tea() throws -> ProtocolGuide {
        try guide([
            row("teachingLab", "Green tea brewing"), row("teachingLab", "Iced tea"),
            row("chemistry", "Iced tea", "Something cold", "Uncle Ben"), row("chemistry", "Tea tray"),
        ])
    }
}

@Suite struct ProtocolGuideTests {
    private typealias F = GuideFixtures

    private func bundledRows() throws -> [[String: Any]] {
        let url = try #require(Bundle.main.url(forResource: "protocol-guide", withExtension: "json"))
        return try #require(JSONSerialization.jsonObject(with: Data(contentsOf: url)) as? [[String: Any]])
    }

    /// Four things in every row and nothing else, so no steps, times or amounts can slip in.
    @Test func everyBundledRowHasItsFourParts() throws {
        for row in try bundledRows() {
            #expect(Set(row.keys) == ["field", "name", "purpose", "source"])
            #expect(row.values.allSatisfy { ($0 as? String)?.isBlank == false }, "\(row)")
        }
    }

    @Test func theBundledListIsWhole() throws {
        let guide = ProtocolGuide.bundled()
        #expect(try bundledRows().count == 84)
        #expect(Set(guide.entries.map { $0.name.lowercased() }).count == guide.entries.count)
        for field in LabField.allCases { #expect((10...11).contains(guide.entries(in: field).count), "\(field)") }
        // The one that two fields list.
        #expect(guide.entries.filter { $0.uses.count > 1 }.map(\.fields) == [[.chemistry, .teachingLab]])
    }

    @Test func rowsWithOneNameBecomeOneEntry() throws {
        let guide = try F.tea()
        #expect(guide.entries.map(\.name) == ["Green tea brewing", "Iced tea", "Tea tray"])
        let iced = try #require(guide["Iced tea"])
        #expect(iced.fields == [.teachingLab, .chemistry])
        #expect(iced.purpose(in: .chemistry) == "Something cold")
        #expect(iced.sources == ["Aunt May", "Uncle Ben"])
        #expect(guide.entries(in: .chemistry).map(\.name) == ["Iced tea", "Tea tray"])
        #expect(guide.entries(in: .teachingLab, matching: "green").map(\.name) == ["Green tea brewing"])
        #expect(guide.entries(in: .teachingLab, matching: "tray").isEmpty)
    }

    @Test func badRowsAreRefused() {
        #expect(throws: ProtocolGuide.Problem.blank(row: 1)) { try F.guide([F.row("chemistry", " ")]) }
        #expect(throws: ProtocolGuide.Problem.blank(row: 1)) { try F.guide([F.row("chemistry", "Tea", "x", "")]) }
        #expect(throws: ProtocolGuide.Problem.unknownField("cooking")) { try F.guide([F.row("cooking", "Tea")]) }
        #expect(throws: ProtocolGuide.Problem.listedTwice("Tea")) { try F.guide([F.row("chemistry", "Tea"), F.row("chemistry", "Tea")]) }
        #expect(throws: (any Error).self) { try F.guide([["field": "chemistry", "name": "Tea"]]) }
    }

    @Test(arguments: [
        ("do I have a protocol for green tea", "green tea"), ("Do we have any protocols for iced tea?", "iced tea"),
        ("have I got a protocol for the tea tray", "tea tray"), ("is there an iced tea protocol", "iced tea"),
        ("do I have my green tea protocol please", "green tea"),
    ])
    func theQuestionIsHeard(_ said: String, _ name: String) {
        #expect(GuideQuestion.parse(Utterance(said)) == ThingRequest(action: .find, kind: .savedProtocol, name: name))
    }

    @Test(arguments: [
        "do I have any tea", "do I have a protocol", "start the tea protocol", "note I have a protocol for tea", "do I have a protocol running",
    ])
    func otherThingsAreNot(_ said: String) { #expect(GuideQuestion.parse(Utterance(said)) == nil) }
}

@MainActor @Suite struct GuideVersionTests {
    private let defaults: UserDefaults
    private let library = ItemKeeper<SavedProtocol>(store: FakeItemStore<SavedProtocol>())
    private let shelf: StarterShelf
    private let desk: ProtocolDesk
    private let flow: VoiceFlow

    init() throws {
        let made = try #require(UserDefaults(suiteName: "guide.\(UUID().uuidString)"))
        defaults = made
        shelf = StarterShelf([], guide: try GuideFixtures.tea(), defaults: made)
        let board = TimerBoard(alerts: FakeAlerts(), store: FakeTimerStore())
        let log = SessionLog(sessions: FakeItemStore<Session>(), notes: FakeItemStore<LogEntry>())
        desk = ProtocolDesk(runs: FakeItemStore<FollowedRun>(), library: library, timers: board, log: log)
        let steps = StepGuide(desk: desk, library: library, board: board)
        let waits = FakeClock()
        flow = VoiceFlow(
            parser: IntentParser(lexicon: try LabLexicon.bundled()), listener: FakeListener(), speaker: FakeSpeaker(), phrases: [],
            wait: { await waits.wait($0) })
        flow.guide = steps
        flow.things = ThingDesk([GuideHandler(shelf: shelf, library: library), steps])
    }

    private func entry(_ name: String) throws -> GuideEntry { try #require(shelf.guide[name]) }

    private func add(_ name: String) throws -> UUID {
        try library.add(ProtocolContent(name: name, steps: [ProtocolStep(name: "Put the kettle on")]))
    }

    // MARK: Links

    @Test func onlyTheFieldsWithSomethingAreShown() {
        #expect(shelf.guideFields(for: [.teachingLab, .plantBiology]) == [.teachingLab])
        #expect(shelf.guideFields(for: Set(LabField.allCases), matching: "tray") == [.chemistry])
        #expect(shelf.guideFields(for: []).isEmpty)
    }

    @Test func hidingLasts() throws {
        #expect(shelf.showsGuide)
        shelf.setGuideHidden(true)
        #expect(!StarterShelf([], guide: shelf.guide, defaults: defaults).showsGuide)
        shelf.setGuideHidden(false)
        #expect(StarterShelf([], guide: shelf.guide, defaults: defaults).showsGuide)
        #expect(!StarterShelf([], defaults: defaults).showsGuide)
    }

    @Test func theSameNameIsOfferedAndNotLinked() throws {
        let iced = try entry("Iced tea")
        let id = try add("iced TEA ")
        _ = try add("Iced tea, large")
        #expect(library.version(of: iced) == nil)
        #expect(library.sameName(as: iced).map(\.id) == [id])
        library.link(id, to: iced)
        #expect(library.version(of: iced)?.id == id)
        #expect(library.sameName(as: iced).isEmpty)
        #expect(library[id]?.guide == GuideLink(entry: "Iced tea", fields: [.teachingLab, .chemistry], source: "Aunt May\nUncle Ben"))
        // Nothing it says has changed.
        #expect(library[id]?.bench.version == 1)
    }

    @Test func aLinkCanBeTakenOffAndPutBack() throws {
        let iced = try entry("Iced tea")
        let id = try add("Ours")
        library.link(id, to: iced, source: "The kitchen wall")
        let link = try #require(library.unlink(id))
        #expect(library.version(of: iced) == nil)
        library.relink(id, link)
        #expect(library[id]?.guide?.source == "The kitchen wall")
        // A deleted protocol leaves the row free, and a copy is not a second version.
        _ = try library.duplicate(id) { "Copy \($0)" }
        library.remove(id)
        #expect(library.version(of: iced) == nil)
    }

    @Test func theLinkIsSavedAndOlderProtocolsStillRead() throws {
        let id = try add("Ours")
        let old = try #require(library[id])
        #expect(!String(decoding: try JSONEncoder().encode(old), as: UTF8.self).contains("guide"))
        library.link(id, to: try entry("Tea tray"))
        let new = try #require(library[id])
        #expect(try JSONDecoder().decode(SavedProtocol.self, from: JSONEncoder().encode(new)) == new)
    }

    // MARK: By voice

    private func ask(_ text: String) async -> String? {
        flow.submit(typed: text)
        await settle()
        return if case .done(let reply) = flow.conversation.phase { reply.text } else { nil }
    }

    @Test func theirOwnComeFirst() async throws {
        _ = try add("Iced tea")
        #expect(await ask("do I have a protocol for iced tea") == "Yes. Iced tea, 1 step.")
    }

    @Test func aLinkedOneIsFoundUnderAnotherName() async throws {
        library.link(try add("Ours"), to: try entry("Tea tray"))
        #expect(await ask("do I have a protocol for the tea tray") == "Yes. Ours, 1 step.")
    }

    @Test func aRowWithoutAVersionSaysSo() async throws {
        let one = try #require(await ask("do I have a protocol for brewing green tea"))
        #expect(one.hasPrefix("Not yet. Green tea brewing is in the list"))
        let all = try #require(await ask("do I have a protocol for tea"))
        #expect(all.contains("Green tea brewing, Iced tea, and Tea tray"))
        #expect(await ask("do I have a protocol for soup") == "No protocol for soup here.")
    }

    @Test func aHiddenGuideIsNotMentioned() async throws {
        shelf.setGuideHidden(true)
        #expect(await ask("do I have a protocol for iced tea") == "No protocol for iced tea here.")
    }

    @Test func aRowCannotBeStarted() async throws {
        _ = await ask("start the iced tea protocol")
        #expect(desk.underWay.isEmpty)
        #expect(library.items.isEmpty)
    }
}
