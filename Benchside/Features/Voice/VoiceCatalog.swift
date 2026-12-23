import AVFAudio
import Observation

/// A voice on this phone, without the system type, so the choice between voices can be tested.
struct VoiceOption: Equatable, Identifiable, Sendable {
    enum Quality: Int, Comparable, Sendable {
        case basic, enhanced, premium
        /// One of the voices that come with the app.
        case natural
        static func < (a: Self, b: Self) -> Bool { a.rawValue < b.rawValue }
    }

    let id: String
    let name: String
    let language: String
    let quality: Quality

    /// Best first: quality, then American English, then the voice iOS itself would use.
    static func ranked(_ voices: [VoiceOption], systemDefault: String?) -> [VoiceOption] {
        voices.filter { $0.language.hasPrefix("en") }.sorted { a, b in
            if a.quality != b.quality { return a.quality > b.quality }
            if (a.language == "en-US") != (b.language == "en-US") { return a.language == "en-US" }
            if (a.id == systemDefault) != (b.id == systemDefault) { return a.id == systemDefault }
            return (a.name, a.id) < (b.name, b.id)
        }
    }
}

/// The voices to choose from, and the one in use: Erlen's own, then the ones of the phone. Everything
/// here is on the phone already. An app cannot download one of Apple's voices, so if there are no
/// others the picker says where in Settings to get one.
@MainActor @Observable final class VoiceCatalog {
    private(set) var options: [VoiceOption] = []
    /// Nil means "use the best one", which improves by itself after a download.
    var chosenID: String? {
        didSet { defaults.set(chosenID, forKey: Self.key) }
    }

    @ObservationIgnored private let defaults: UserDefaults
    private static let key = "voice.chosen"

    init(defaults: UserDefaults = .standard) {
        self.defaults = defaults
        chosenID = defaults.string(forKey: Self.key)
    }

    var current: VoiceOption? { options.first { $0.id == chosenID } ?? options.first }
    var naturalOptions: [VoiceOption] { options.filter { $0.quality == .natural } }
    var phoneOptions: [VoiceOption] { options.filter { $0.quality != .natural } }
    /// The chosen voice if it is one of the phone's, or the best of those.
    var phoneVoice: VoiceOption? { phoneOptions.first { $0.id == chosenID } ?? phoneOptions.first }
    var hasOnlyBasicVoices: Bool { !options.contains { $0.quality > .basic } }

    /// The first call can take a while, since iOS starts a service for it. It runs off the
    /// main thread so the first screen never waits. Until then the system voice is used.
    func refresh() async {
        options = await Task.detached(priority: .userInitiated) { Self.installed() }.value
    }

    private nonisolated static func installed() -> [VoiceOption] {
        let voices = AVSpeechSynthesisVoice.speechVoices().compactMap { voice -> VoiceOption? in
            // Novelty voices sing or whisper. Eloquence is the old screen reader sound.
            guard voice.voiceTraits.isDisjoint(with: [.isNoveltyVoice, .isPersonalVoice]),
                !voice.identifier.contains("eloquence") else { return nil }
            let quality: VoiceOption.Quality = switch voice.quality {
            case .premium: .premium
            case .enhanced: .enhanced
            default: .basic
            }
            return VoiceOption(id: voice.identifier, name: voice.name, language: voice.language, quality: quality)
        }
        return NaturalVoice.installed().map(\.option) + VoiceOption.ranked(voices, systemDefault: AVSpeechSynthesisVoice(language: "en-US")?.identifier)
    }
}
