import Foundation

/// A voice that comes with the app. Erlen starts with the first one. The welcome shows the first five, so
/// those are two men, two women and one in between. Nothing in the app says which is which: people pick by
/// ear. The raw value is saved as the person's choice, so do not rename it.
enum NaturalVoice: String, CaseIterable, Sendable {
    case puck = "erlen.puck"
    case heart = "erlen.heart"
    case robin = "erlen.robin"
    case george = "erlen.george"
    case emma = "erlen.emma"
    case fenrir = "erlen.fenrir"
    case bella = "erlen.bella"

    static let model = "model_q8f16.onnx"
    static let tokenizer = "tokenizer.json"

    /// The names they have where the model was published. Robin is half of each of two voices, which lands
    /// between a man's voice and a woman's.
    var files: [String] {
        switch self {
        case .puck: ["am_puck.bin"]
        case .heart: ["af_heart.bin"]
        case .robin: ["am_fenrir.bin", "af_heart.bin"]
        case .george: ["bm_george.bin"]
        case .emma: ["bf_emma.bin"]
        case .fenrir: ["am_fenrir.bin"]
        case .bella: ["af_bella.bin"]
        }
    }

    var accent: SpokenAccent {
        switch self {
        case .puck, .heart, .robin, .fenrir, .bella: .american
        case .emma, .george: .british
        }
    }

    var option: VoiceOption {
        VoiceOption(
            id: rawValue, name: String(rawValue.dropFirst("erlen.".count)).capitalized,
            language: accent == .british ? "en-GB" : "en-US", quality: .natural)
    }

    /// Empty if the app was built without the engine or the voice files. `fetch-voices.sh` gets them.
    static func installed(in bundle: Bundle = .main) -> [NaturalVoice] {
        func has(_ name: String) -> Bool { bundle.url(forResource: name, withExtension: nil) != nil }
        guard NaturalSpeechMaker.isAvailable, has(model), has(tokenizer) else { return [] }
        return allCases.filter { $0.files.allSatisfy(has) }
    }
}
