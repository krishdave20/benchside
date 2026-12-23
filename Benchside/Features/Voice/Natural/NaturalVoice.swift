import Foundation

/// A voice that comes with the app. Erlen starts with the first one. The welcome shows the first four, so
/// those are two men and two women, two American and two British. The raw value is saved as the person's
/// choice, so do not rename it.
enum NaturalVoice: String, CaseIterable, Sendable {
    case puck = "erlen.puck"
    case george = "erlen.george"
    case heart = "erlen.heart"
    case emma = "erlen.emma"
    case fenrir = "erlen.fenrir"
    case bella = "erlen.bella"

    static let model = "model_q8f16.onnx"
    static let tokenizer = "tokenizer.json"

    /// The name it has where the model was published.
    var file: String {
        switch self {
        case .heart: "af_heart.bin"
        case .bella: "af_bella.bin"
        case .puck: "am_puck.bin"
        case .fenrir: "am_fenrir.bin"
        case .emma: "bf_emma.bin"
        case .george: "bm_george.bin"
        }
    }

    var accent: SpokenAccent {
        switch self {
        case .heart, .bella, .puck, .fenrir: .american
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
        return allCases.filter { has($0.file) }
    }
}
