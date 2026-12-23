import Foundation
import Lexicon
import Testing

@testable import Benchside

/// When a session turns the microphone on and off.
@MainActor @Suite struct SessionEarTests {
    let listener = FakeListener()
    let clock = FakeClock()
    let defaults: UserDefaults
    let session = UUID()

    init() throws {
        let name = "SessionEarTests.\(UUID().uuidString)"
        defaults = try #require(UserDefaults(suiteName: name))
        defaults.removePersistentDomain(forName: name)
    }

    private func makeEar() throws -> SessionEar {
        let clock = clock
        let flow = VoiceFlow(
            parser: IntentParser(lexicon: try LabLexicon.bundled()), listener: listener, speaker: FakeSpeaker(),
            phrases: [], wait: { await clock.wait($0) })
        return SessionEar(flow: flow, defaults: defaults)
    }

    @Test func theFirstSessionExplainsBeforeAnythingListens() async throws {
        let ear = try makeEar()
        #expect(ear.start())
        await settle()
        #expect(listener.openings == 0)
        #expect(!ear.flow.isHandsFree)
        ear.answer(.yes)
        ear.explained()
        await until { listener.isOpen }
        #expect(ear.flow.activity == .waiting)
    }

    @Test func noMeansNoForLaterSessionsToo() async throws {
        let ear = try makeEar()
        _ = ear.start()
        ear.answer(.no)
        ear.explained()
        ear.end()
        #expect(!ear.start())
        await settle()
        #expect(listener.openings == 0)
    }

    /// Swiping the sheet away is not an answer.
    @Test func withoutAnAnswerItAsksAgainNextTime() throws {
        let ear = try makeEar()
        _ = ear.start()
        ear.explained()
        #expect(!ear.flow.isHandsFree)
        ear.end()
        #expect(ear.start())
    }

    @Test func endingTurnsOffWhatTheStartTurnedOn() async throws {
        let ear = try makeEar()
        ear.answer(.yes)
        #expect(!ear.start())
        #expect(defaults.bool(forKey: "handsFreeFromSession"))
        await until { listener.isOpen }
        ear.end()
        #expect(!ear.flow.isHandsFree)
        #expect(!listener.isOpen)
        #expect(!defaults.bool(forKey: "handsFreeFromSession"))
    }

    @Test func handsFreeFromBeforeTheSessionStaysOn() throws {
        let ear = try makeEar()
        ear.answer(.yes)
        ear.flow.setHandsFree(true)
        _ = ear.start()
        #expect(!defaults.bool(forKey: "handsFreeFromSession"))
        ear.end()
        #expect(ear.flow.isHandsFree)
    }

    /// The answer was taken back while a session goes on.
    @Test(arguments: [true, false]) func withoutTheConsentNothingListens(isMuted: Bool) async throws {
        let ear = try makeEar()
        ear.answer(.yes)
        _ = ear.start()
        await until { listener.isOpen }
        #expect(defaults.bool(forKey: "voice.handsFree"))
        if isMuted { ear.flow.setMuted(true) }
        defaults.removeObject(forKey: "sessionEar")
        #expect(ear.wish == .unasked)
        ear.wishChanged(inSession: true)
        // What the view does when hands-free changes.
        ear.handsFreeChanged()
        ear.flow.enter(.bench, handsFree: defaults.bool(forKey: "voice.handsFree"))
        await settle()
        #expect(!ear.flow.isHandsFree)
        #expect(!listener.isOpen)
    }

    @Test func handsFreeChosenOnTheBenchOutlastsTheConsent() throws {
        let ear = try makeEar()
        ear.flow.setHandsFree(true)
        ear.answer(.yes)
        _ = ear.start()
        ear.answer(.no)
        ear.wishChanged(inSession: true)
        #expect(ear.flow.isHandsFree)
    }

    @Test func sayingYesInSettingsCountsForThisSession() async throws {
        let ear = try makeEar()
        ear.answer(.no)
        _ = ear.start()
        ear.answer(.yes)
        ear.wishChanged(inSession: false)
        #expect(!ear.flow.isHandsFree, "nothing to listen for without a session")
        ear.wishChanged(inSession: true)
        await until { listener.isOpen }
        ear.end()
        #expect(!defaults.bool(forKey: "voice.handsFree"))
        #expect(!listener.isOpen)
    }

    /// Chosen on the Bench page, or by a session of an older version: both go with the account.
    @Test(arguments: [true, false]) func deletingTheAccountTurnsHandsFreeOff(isFromSession: Bool) async throws {
        let ear = try makeEar()
        ear.flow.enter(.bench, handsFree: false)
        ear.flow.setHandsFree(true)
        defaults.set(true, forKey: "voice.handsFree")
        defaults.set(isFromSession, forKey: "handsFreeFromSession")
        defaults.set(session.uuidString, forKey: "sessionMuted")
        await until { listener.isOpen }
        ear.accountDeleted()
        EraseRule.clear([.always], in: defaults)
        #expect(!listener.isOpen)
        for key in ["voice.handsFree", "handsFreeFromSession"] { #expect(defaults.object(forKey: key) == nil, "\(key)") }
        #expect(defaults.string(forKey: "sessionMuted") == session.uuidString)
        ear.flow.enter(.bench, handsFree: defaults.bool(forKey: "voice.handsFree"))
        await settle()
        #expect(!listener.isOpen)
        #expect(!ear.flow.isHandsFree)
    }

    @Test func theExplanationWaitsUntilNothingIsInTheWay() async throws {
        let ear = try makeEar()
        var covers = 3
        #expect(await ear.canExplain(isCovered: { covers > 0 }, isInSession: { true }, wait: { covers -= 1 }))
        #expect(covers == 0)
        #expect(await !ear.canExplain(isCovered: { false }, isInSession: { false }), "the session is over")
        ear.answer(.no)
        #expect(await !ear.canExplain(isCovered: { false }, isInSession: { true }), "answered in Settings")
    }

    @Test func aMuteOutlastsAClosedApp() async throws {
        let ear = try makeEar()
        ear.answer(.yes)
        _ = ear.start()
        ear.flow.setMuted(true)
        ear.muteChanged(in: session)
        // The app starts again.
        let later = try makeEar()
        later.restore(in: session)
        later.flow.enter(.bench, handsFree: true)
        await settle()
        #expect(later.flow.isMuted)
        #expect(!listener.isOpen)
        #expect(EarState(later.flow) == .muted)
        // Another session is not muted by it.
        let other = try makeEar()
        other.restore(in: UUID())
        #expect(!other.flow.isMuted)
    }

    @Test func handsFreeOffAndOnAgainListens() async throws {
        let ear = try makeEar()
        ear.flow.setHandsFree(true)
        ear.flow.setMuted(true)
        ear.flow.setHandsFree(false)
        ear.handsFreeChanged()
        ear.flow.setHandsFree(true)
        await until { listener.isOpen }
        #expect(EarState(ear.flow) == .waiting)
    }

    @Test func everyStateHasWords() {
        for state in EarState.allCases { #expect(Copy.lookup("ear.\(state.rawValue)") != nil, "\(state)") }
    }
}
