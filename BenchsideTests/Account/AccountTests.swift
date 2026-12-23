import Foundation
import Testing

@testable import Benchside

/// The account is one small profile. Whatever happens to it, everything else has to stay as it was.
@MainActor struct AccountTests {
    private let defaults: UserDefaults
    private let keeper: ProfileKeeper
    private let stocks = FakeItemStore<Stock>()
    private let locations = FakeItemStore<Location>()
    private let sessions = FakeItemStore<Session>()
    private let notes = FakeItemStore<LogEntry>()
    private let protocols = FakeItemStore<SavedProtocol>()
    private let marks = FakeItemStore<NoteMark>()
    private let meetings = FakeItemStore<LabMeeting>()
    private let log: SessionLog
    private let eraser: AccountEraser

    init() throws {
        defaults = try #require(UserDefaults(suiteName: "account.\(UUID())"))
        keeper = ProfileKeeper(defaults: defaults)
        let door = Location(name: "Door")
        locations.saved = [door]
        stocks.saved = [Stock(name: "Kan", concentration: try LabelConcentration(50, .milligramsPerMilliliter), location: door.id, initials: "AT")]
        protocols.saved = [SavedProtocol(bench: try BenchProtocol(ProtocolContent(name: "Miniprep", steps: [ProtocolStep(name: "Spin")])))]
        log = SessionLog(sessions: sessions, notes: notes)
        log.addNote("outside a session")
        log.start()
        log.addNote("in a past session")
        log.end()
        let shelf = ItemKeeper(store: stocks)
        let week = MyWeek(log: log, marks: marks, meetings: meetings, drafts: FakeItemStore<MethodsDraft>(), defaults: defaults)
        eraser = AccountEraser(
            keeper: keeper, shelf: shelf, places: LocationBook(keeper: ItemKeeper(store: locations), holders: [shelf]),
            log: log, protocols: ItemKeeper(store: protocols),
            week: week, calendar: CalendarBook(reader: FakeCalendars(), week: week, defaults: defaults), defaults: defaults)
    }

    /// Everything in the files, as saved.
    private struct Files: Equatable {
        let stocks: [Stock], locations: [Location], sessions: [Session], notes: [LogEntry], protocols: [SavedProtocol]
    }
    private var files: Files {
        Files(
            stocks: stocks.saved, locations: locations.saved, sessions: sessions.saved, notes: notes.saved,
            protocols: protocols.saved)
    }

    @Test func makingAnAccountTouchesNothingElse() {
        let before = files
        keeper.makeAccount(Profile(name: "Ada Test", fields: [.chemistry]))
        #expect(files == before)
        let reopened = ProfileKeeper(defaults: defaults)
        #expect(reopened.profile == Profile(name: "Ada Test", fields: [.chemistry], isAccount: true))
        #expect(!reopened.offersAccount)
    }

    @Test func skippingTouchesNothingAndIsRemembered() {
        keeper.profile.name = "Ada Test"
        let before = files
        #expect(keeper.offersAccount)
        var draft = keeper.profile
        draft.fields = [.chemistry]
        keeper.turnDownAccount(keeping: draft)
        #expect(files == before)
        let reopened = ProfileKeeper(defaults: defaults)
        #expect(!reopened.offersAccount && !reopened.profile.isAccount)
        #expect(reopened.profile.name == "Ada Test", "A name typed in Settings stays.")
        #expect(reopened.profile.fields == [.chemistry], "So does what was picked before the skip.")
    }

    @Test func deletingTheAccountClearsOnlyTheProfile() {
        keeper.makeAccount(Profile(name: "Ada Test", typedInitials: "AX", fields: [.chemistry], experience: .experienced))
        let before = files
        #expect(eraser.delete())
        #expect(files == before, "Initials on a bottle stay too.")
        let reopened = ProfileKeeper(defaults: defaults)
        #expect(reopened.profile == Profile())
        #expect(!reopened.offersAccount, "Nobody who deleted it is asked again.")
    }

    /// `EraseRuleTests` has the plans and the sheets.
    @Test(arguments: [AccountEraser.Extra.bottles, .sessions, .protocols]) func onlyWhatWasPickedGoesToo(extra: AccountEraser.Extra) {
        let before = files
        #expect(eraser.count(extra) > 0)
        #expect(eraser.delete(alongWith: [extra]))
        #expect(eraser.count(extra) == 0)
        #expect((files.stocks == before.stocks && files.locations == before.locations) == (extra != .bottles))
        #expect((files.sessions == before.sessions && files.notes == before.notes) == (extra != .sessions))
        #expect((files.protocols == before.protocols) == (extra != .protocols))
        log.undoRemove()
        #expect(eraser.count(extra) == 0, "The Notebook must not offer to put it back.")
    }

    @Test func theRunningSessionStays() throws {
        log.start()
        log.addNote("still at it")
        let running = try #require(log.current)
        #expect(eraser.delete(alongWith: [.sessions]))
        #expect(sessions.saved == [running] && log.current == running)
    }

    @Test func aFailedDeleteIsNotCalledDone() {
        stocks.isBroken = true
        #expect(!eraser.delete(alongWith: [.bottles]))
    }

    @Test func theQuestionNamesWhatGoes() {
        let text = AccountText()
        #expect(text.deleteQuestion([], count: eraser.count).contains(Copy.text("account.delete.keeps")))
        let both = text.deleteQuestion([.bottles, .protocols], count: eraser.count)
        #expect(both.contains("(2)") && both.contains("(1)") && !both.contains(Copy.text("account.delete.keeps")))
    }

    @Test func itNeverOpensOverSomethingRunning() {
        func opens(_ offers: Bool = true, timers: Int = 0, session: Bool = false, protocols: Int = 0) -> Bool {
            OnboardingRule.opens(offersAccount: offers, timers: timers, isInSession: session, protocolsUnderWay: protocols)
        }
        #expect(opens())
        #expect(!opens(false) && !opens(timers: 1) && !opens(session: true) && !opens(protocols: 1))
    }

    @Test func aNameIsKeptAsTyped() {
        #expect(ProfileLine.saved("Ada ") == "Ada ")
        #expect(ProfileLine.saved("  ") == nil)
        #expect(ProfileLine.saved("") == nil)
    }

    @Test func aChosenVoiceIsAlwaysInTheShortList() {
        let voices = (1...6).map { VoiceOption(id: "\($0)", name: "Voice \($0)", language: "en-US", quality: .basic) }
        #expect(VoiceStep.shortlist(voices, chosen: nil).map(\.id) == ["1", "2", "3", "4", "5"])
        #expect(VoiceStep.shortlist(voices, chosen: "2").map(\.id) == ["1", "2", "3", "4", "5"])
        #expect(VoiceStep.shortlist(voices, chosen: "6").map(\.id) == ["1", "2", "3", "4", "6"])
        #expect(VoiceStep.shortlist([], chosen: "6").isEmpty)
    }

    @Test func whatTheyDoMostIsKeptAndOlderProfilesOpen() throws {
        keeper.makeAccount(Profile(name: "Ada Test", work: [.pcr, .buffers]))
        #expect(ProfileKeeper(defaults: defaults).profile.work == [.pcr, .buffers])
        #expect(keeper.profile.callName == "Ada")
        let old = Data(#"{"name":"Ada","fields":["chemistry"],"work":["pcr","somethingNewer"],"isAccount":true}"#.utf8)
        #expect(try JSONDecoder().decode(Profile.self, from: old).work == [.pcr])
        let older = Data(#"{"name":"Ada"}"#.utf8)
        #expect(try JSONDecoder().decode(Profile.self, from: older) == Profile(name: "Ada"))
    }

    @Test func theirCalculatorsComeFirstAndNoneIsLost() {
        #expect(Calculator.first(for: []).isEmpty)
        #expect(Calculator.Group.inOrder(for: []) == Calculator.Group.allCases)
        #expect(Calculator.first(for: [.cellCulture]).first == .cellCount)
        #expect(Calculator.Group.inOrder(for: [.cellCulture]).first == .cells)
        for work in BenchWork.allCases {
            #expect(!Calculator.first(for: [work]).isEmpty)
            #expect(Set(Calculator.Group.inOrder(for: [work])) == Set(Calculator.Group.allCases))
        }
        let all = Calculator.first(for: Set(BenchWork.allCases))
        #expect(Set(all).count == all.count, "Each one once.")
    }

    @Test func everyQuestionHasItsLines() {
        for name in ["hello", "field", "work", "experience"] {
            #expect(Copy.lookup("meet.chat.\(name)") != nil && Copy.lookup("meet.chat.\(name).answer") != nil, "\(name)")
        }
        for name in ["chatty", "voice"] { #expect(Copy.lookup("meet.chat.\(name)") != nil, "\(name)") }
        #expect(Set(Chattiness.allCases.map(\.sample)).count == 3, "Each way of talking has to sound different.")
    }

    @Test func everyChoiceHasWords() {
        let keys = LabField.allCases.map { "field.\($0.rawValue)" } + ResearchExperience.allCases.map { "experience.\($0.rawValue)" }
            + BenchWork.allCases.map { "work.\($0.rawValue)" } + Chattiness.allCases.map { "chatty.\($0.rawValue)" }
        for key in keys { #expect(Copy.lookup(key) != nil, "\(key)") }
    }
}
