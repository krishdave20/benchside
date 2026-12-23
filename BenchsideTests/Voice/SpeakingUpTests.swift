import Foundation
import Lexicon
import Testing

@testable import Benchside

/// When he may speak without being asked.
@Suite struct SpeakingRulesTests {
    private let start = TimerFixtures.start

    private func update(_ id: String, _ topic: SpokenUpdate.Topic = .timer, at seconds: Double = 0, for length: Double = 60) -> SpokenUpdate {
        SpokenUpdate(
            id: id, topic: topic, due: start + seconds, expires: start + seconds + length, text: id.uppercased() + ".")
    }

    private func moment(
        _ seconds: Double = 0, _ setting: SpeaksUp = .always, headphones: Bool = false, busy: Bool = false, talk: Double? = nil
    ) -> SpeakingRules.Moment {
        // Late enough for something that was due at `seconds`.
        let now = start + SpeakingRules.gather
        return .init(
            date: now + seconds, setting: setting, hasHeadphones: headphones, isBusy: busy, lastTalk: talk.map { now + $0 })
    }

    @Test func neverIsWhatItStartsWith() throws {
        let defaults = try #require(UserDefaults(suiteName: "speaks.\(UUID())"))
        #expect(SpeaksUp.saved(in: defaults) == .never)
        defaults.set("nonsense", forKey: SpeaksUp.key)
        #expect(SpeaksUp.saved(in: defaults) == .never)
    }

    @Test(arguments: [
        (SpeaksUp.never, false, false), (.never, true, false), (.headphones, false, false), (.headphones, true, true),
        (.always, false, true), (.always, true, true),
    ])
    func theSettingDecides(setting: SpeaksUp, headphones: Bool, speaks: Bool) {
        var rules = SpeakingRules()
        #expect((rules.next([update("a")], at: moment(0, setting, headphones: headphones)) != nil) == speaks)
    }

    @Test func nothingIsSaidTwiceOrEarlyOrLate() {
        var rules = SpeakingRules()
        let updates = [update("a", at: 10)]
        #expect(rules.next(updates, at: moment(9)) == nil)
        #expect(rules.next(updates, at: moment(10)) == "A.")
        #expect(rules.next(updates, at: moment(11)) == nil)
        #expect(rules.next([update("b")], at: moment(60)) == nil)
    }

    @Test func whatComesTogetherIsSaidTogether() {
        var rules = SpeakingRules()
        #expect(rules.next([update("next", .step), update("spin")], at: moment()) == "SPIN. NEXT.")
    }

    @Test func whatLandsASecondLaterJoinsIn() {
        var rules = SpeakingRules()
        let updates = [update("spin", at: 0), update("next", .step, at: 1)]
        #expect(rules.next(updates, at: moment(-1)) == nil)
        #expect(rules.next(updates, at: moment(0)) == "SPIN. NEXT.")
    }

    @Test func aLongListIsSplit() {
        var rules = SpeakingRules()
        let updates = ["a", "b", "c", "d"].map { update($0) }
        #expect(rules.next(updates, at: moment()) == "A. B. C.")
        #expect(rules.next(updates, at: moment(1)) == "D.")
    }

    @Test func heWaitsUntilNobodyIsBusy() {
        var rules = SpeakingRules()
        #expect(rules.next([update("a")], at: moment(0, busy: true)) == nil)
        #expect(rules.next([update("a")], at: moment(5)) == "A.")
        #expect(rules.next([update("b")], at: moment(5, busy: true)) == nil)
        #expect(rules.next([update("b")], at: moment(61)) == nil)
    }

    @Test func heWaitsForAPauseButNotForever() {
        var rules = SpeakingRules()
        #expect(rules.next([update("a")], at: moment(0, talk: 0)) == nil)
        #expect(rules.next([update("a")], at: moment(3, talk: 1)) == "A.")
        #expect(rules.next([update("b")], at: moment(10, talk: 10)) == nil)
        #expect(rules.next([update("b")], at: moment(20, talk: 20)) == nil)
        #expect(rules.next([update("b")], at: moment(22, talk: 22)) == "B.")
    }

    @Test func whatWasMissedDoesNotComeBack() {
        var rules = SpeakingRules()
        #expect(rules.next([update("a")], at: moment(0, .headphones)) == nil)
        #expect(rules.next([update("a")], at: moment(1, .headphones, headphones: true)) == nil)
        rules.isQuiet = true
        #expect(rules.next([update("b")], at: moment()) == nil)
        rules.isQuiet = false
        #expect(rules.next([update("b")], at: moment()) == nil)
        #expect(rules.next([update("c")], at: moment()) == "C.")
    }
}

/// What the timers have to say.
@MainActor @Suite struct TimerCuesTests {
    private final class Bench {
        var now = TimerFixtures.start
        var set = TimerSet()
    }
    private let bench = Bench()
    private let cues: TimerCues

    init() {
        let bench = bench
        cues = TimerCues(timers: { bench.set }, now: { bench.now })
    }

    private func add(_ name: String?, _ minutes: Double) throws {
        bench.set.add(try TimerRun(name: name, duration: TimeSpan(minutes, .minutes), start: bench.now))
    }

    private func current(after seconds: Double) -> [String] {
        bench.now = TimerFixtures.start + seconds
        return cues.spokenUpdates.filter { $0.isCurrent(at: bench.now) }.map(\.text)
    }

    @Test func saysTwoMinutesOnlyWhenItIsTwoMinutes() throws {
        try add("gel 2", 10)
        #expect(current(after: 479).isEmpty)
        #expect(current(after: 480) == ["Gel 2: two minutes left."])
        #expect(current(after: 500).isEmpty)
        #expect(current(after: 600) == ["Gel 2: time's up."])
    }

    @Test func aShortTimerOnlySaysItIsDone() throws {
        try add("spin 1", 1)
        #expect(current(after: 0).isEmpty)
        #expect(current(after: 60) == ["Spin 1: time's up."])
    }

    @Test func aPausedTimerIsSilent() throws {
        try add("gel 2", 10)
        let id = bench.set.runs[0].id
        _ = bench.set.change(id) { $0.pause(at: TimerFixtures.start + 60) }
        #expect(current(after: 480).isEmpty && current(after: 600).isEmpty)
    }

    @Test func asksOnceIfAnybodyIsThere() throws {
        try add("gel 2", 10)
        #expect(current(after: 899).isEmpty)
        #expect(current(after: 900) == ["Still there? Gel 2 ended five minutes ago."])
        cues.lastSeen = TimerFixtures.start + 700
        #expect(current(after: 901).isEmpty)
    }

    @Test func pointsOutTwoAtOnceEarly() throws {
        try add("gel 2", 10)
        try add("PCR 3", 10.5)
        #expect(current(after: 299).isEmpty)
        #expect(current(after: 300) == ["Gel 2 and PCR 3 end at almost the same time."])
    }

    @Test func tellsWhatEndedWhileTheAppWasClosed() throws {
        try add("gel 2", 10)
        try add("spin 1", 12)
        try add("block 4", 60)
        bench.now = TimerFixtures.start + 900
        cues.cameBack(after: TimerFixtures.start + 60)
        #expect(current(after: 901) == ["While you were gone, these ended: Gel 2 and Spin 1."])
    }
}

/// From something due to what is heard.
@MainActor @Suite(.timeLimit(.minutes(1))) struct SpeakingUpTests {
    private final class Source: SpokenUpdateSource { var spokenUpdates: [SpokenUpdate] = [] }
    private final class Sound: SoundWatching {
        var hasHeadphones = true
        var isOnCall = false
        /// The headphones are gone by the time the sound starts.
        var losesHeadphones = false
        private(set) var isOurs = false
        func begin() {
            isOurs = true
            if losesHeadphones { hasHeadphones = false }
        }
        func end() { isOurs = false }
    }
    private let source = Source()
    private let sound = Sound()
    private let speaker = FakeSpeaker()
    private let listener = FakeListener()
    private let clock = FakeClock()
    private let flow: VoiceFlow
    private let speaking: SpeakingUp
    private let defaults: UserDefaults

    init() throws {
        let clock = clock
        defaults = try #require(UserDefaults(suiteName: "speaking.\(UUID())"))
        defaults.set(SpeaksUp.headphones.rawValue, forKey: SpeaksUp.key)
        flow = VoiceFlow(
            parser: IntentParser(lexicon: try LabLexicon.bundled()), listener: listener, speaker: speaker, phrases: [],
            wait: { await clock.wait($0) })
        speaking = SpeakingUp(sources: [source], flow: flow, sound: sound, defaults: defaults)
        let speaking = speaking
        flow.quiet = { speaking.quiet() }
    }

    private func due(_ id: String) {
        source.spokenUpdates.append(
            SpokenUpdate(id: id, topic: .timer, due: .now - 5, expires: .now + 600, text: "\(id) is done."))
    }

    /// Starts a check, and gives back the task so a test can look in the middle of it.
    private func check() -> Task<Void, Never> { Task { await speaking.check() } }

    @Test func saysItAndGivesTheSoundBack() async {
        due("Gel")
        let task = check()
        await until { speaker.said == ["Gel is done."] }
        #expect(sound.isOurs && speaking.saying == "Gel is done.")
        await until { clock.isWaiting(.reopen) }
        await clock.fire(.reopen)
        await task.value
        #expect(!sound.isOurs && speaking.saying == nil && flow.activity == .still)
        await check().value
        #expect(speaker.said.count == 1)
    }

    /// The microphone is closed while he speaks, so he cannot call himself.
    @Test func doesNotHearHimself() async {
        flow.setHandsFree(true)
        await until { flow.activity == .waiting && listener.isOpen }
        speaker.isSlow = true
        due("Gel")
        let task = check()
        await until { flow.activity == .speaking }
        #expect(!listener.isOpen)
        speaker.stop()
        await until { clock.isWaiting(.reopen) }
        #expect(!listener.isOpen)
        await clock.fire(.reopen)
        await task.value
        await until { flow.activity == .waiting && listener.isOpen }
        flow.setHandsFree(false)
    }

    /// Hands-free only listens on a screen that shows it.
    @Test func speakingOnAnotherTabLeavesTheMicrophoneClosed() async {
        flow.enter(.bench, handsFree: true)
        await until { flow.activity == .waiting && listener.isOpen }
        flow.leave(.bench)
        due("Gel")
        let task = check()
        await clock.fire(.reopen)
        await task.value
        await settle()
        #expect(speaker.said.count == 1 && !listener.isOpen && flow.activity == .still)
        flow.enter(.bench, handsFree: true)
        await until { flow.activity == .waiting && listener.isOpen }
        flow.setHandsFree(false)
    }

    @Test func changingTabsDoesNotCutHimOff() async {
        flow.enter(.bench, handsFree: false)
        speaker.isSlow = true
        due("Gel")
        let task = check()
        await until { flow.activity == .speaking }
        flow.leave(.bench)
        #expect(flow.activity == .speaking && sound.isOurs)
        speaking.leave()
        await task.value
        #expect(flow.activity == .still && !sound.isOurs)
    }

    @Test func takingTheHeadphonesOutStopsHim() async {
        speaker.isSlow = true
        due("Gel")
        let task = check()
        await until { flow.activity == .speaking }
        sound.hasHeadphones = false
        speaking.soundMoved()
        await task.value
        #expect(flow.activity == .still && !sound.isOurs && speaking.saying == nil)
    }

    @Test func neverMovesToTheSpeakerOfThePhone() async {
        sound.losesHeadphones = true
        due("Gel")
        await check().value
        #expect(speaker.said.isEmpty && !sound.isOurs)
    }

    @Test func waitsWhileSomethingIsAskedAndDuringACall() async {
        due("Gel")
        sound.isOnCall = true
        await check().value
        sound.isOnCall = false
        flow.submit(typed: "set a timer")
        await settle()
        #expect(flow.isBusy)
        await check().value
        #expect(speaker.said.isEmpty)
    }

    @Test func notNowLastsForTheSession() async {
        flow.submit(typed: "not now")
        await settle()
        #expect(speaking.isQuiet)
        due("Gel")
        await check().value
        #expect(speaker.said.isEmpty)
        speaking.sessionChanged()
        await check().value
        #expect(speaker.said.isEmpty)
        #expect(!speaking.isQuiet)
    }

    @Test func openingTheAppAgainRepeatsNothing() async {
        due("Gel")
        let task = check()
        await until { clock.isWaiting(.reopen) }
        await clock.fire(.reopen)
        await task.value
        let again = SpeakingUp(sources: [source], flow: flow, sound: sound, defaults: defaults)
        await again.check()
        #expect(speaker.said.count == 1)
    }

    @Test func neverMeansNever() async {
        defaults.set(SpeaksUp.never.rawValue, forKey: SpeaksUp.key)
        due("Gel")
        await check().value
        #expect(speaker.said.isEmpty)
    }
}
