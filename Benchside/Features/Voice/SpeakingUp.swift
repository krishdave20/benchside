import Foundation
import Observation

/// What the phone knows about its sound. `PhoneSound` is the real one.
@MainActor protocol SoundWatching: AnyObject {
    var hasHeadphones: Bool { get }
    var isOnCall: Bool { get }
    /// Other sound gets quieter for a moment, and comes back.
    func begin()
    func end()
}

/// Asks every part of the app what there is to say, and says what `SpeakingRules` lets through.
@MainActor @Observable final class SpeakingUp {
    /// Shown while it is said and a little longer, with a button to stop him.
    private(set) var saying: String?

    @ObservationIgnored private let sources: [any SpokenUpdateSource]
    @ObservationIgnored private let flow: VoiceFlow
    @ObservationIgnored private let sound: any SoundWatching
    @ObservationIgnored private let defaults: UserDefaults
    @ObservationIgnored private let now: () -> Date
    @ObservationIgnored private var rules: SpeakingRules
    private static let settledKey = "voice.speaksUp.settled"

    init(
        sources: [any SpokenUpdateSource], flow: VoiceFlow, sound: any SoundWatching, defaults: UserDefaults = .standard,
        now: @escaping () -> Date = { .now }
    ) {
        self.sources = sources
        self.flow = flow
        self.sound = sound
        self.defaults = defaults
        self.now = now
        // Kept, so that opening the app again does not repeat what was already said.
        rules = SpeakingRules(settled: Set(defaults.stringArray(forKey: Self.settledKey) ?? []))
    }

    var isQuiet: Bool { rules.isQuiet }
    private var setting: SpeaksUp { .saved(in: defaults) }

    /// "Not now", by voice or with the button.
    func quiet() {
        rules.isQuiet = true
        hush()
    }

    /// The app went to the background, where it has no sound.
    func leave() { hush() }

    /// A session started or ended, so "for the rest of the session" is over.
    func sessionChanged() { rules.isQuiet = false }

    /// The headphones came out, or something else changed where sound goes. It never moves to the
    /// phone's own speaker.
    func soundMoved() {
        guard saying != nil, setting == .headphones, !sound.hasHeadphones else { return }
        hush()
    }

    /// Called every second or two while the app is open.
    func check() async {
        guard saying == nil, setting != .never else { return }
        let updates = sources.flatMap(\.spokenUpdates)
        let moment = SpeakingRules.Moment(
            date: now(), setting: setting, hasHeadphones: sound.hasHeadphones, isBusy: flow.isBusy || sound.isOnCall,
            lastTalk: flow.lastTalk)
        let known = rules.settled
        let text = rules.next(updates, at: moment)
        if rules.settled != known { remember(updates) }
        guard let text else { return }
        saying = text
        await flow.speakUp(text, begin: { [self] in
            sound.begin()
            // Taking the sound over can move it, so this is checked again right before he speaks.
            return setting == .always || sound.hasHeadphones
        }, end: { [self] in sound.end() })
        saying = nil
    }

    private func hush() {
        flow.hush()
        saying = nil
    }

    /// Only what could still come up again.
    private func remember(_ updates: [SpokenUpdate]) {
        defaults.set(updates.map(\.id).filter(rules.settled.contains), forKey: Self.settledKey)
    }
}
