import Foundation

#if canImport(SpeechRuntime)
import SpeechRuntime
#endif

enum NaturalSpeechError: Error, Equatable {
    case unknownPhoneme(String)
    case badLength(Int)
    case badVoiceFile
    /// The model returned something that is not sound. The fp16 model does this for some voices.
    case badAudio
    /// The app was built without the SpeechRuntime package.
    case noRuntime
    case runtime(String)
}

/// Makes speech from phonemes with a Kokoro model, on this phone. A trial: nothing in the app
/// uses it yet.
///
/// An actor runs one call at a time. This one runs on its own queue, because making speech keeps
/// a thread busy for a second or more, and Swift's shared threads are too few to block.
actor NaturalSpeechMaker {
    static let sampleRate = 24_000.0

    static var isAvailable: Bool {
        #if canImport(SpeechRuntime)
        true
        #else
        false
        #endif
    }

    private let queue = DispatchSerialQueue(label: "natural-speech", qos: .userInitiated)
    nonisolated var unownedExecutor: UnownedSerialExecutor { queue.asUnownedSerialExecutor() }

    private let model: URL
    private let threads: Int
    private let phonemeTokens: PhonemeTokens
    private var session: SpeechSession?

    /// Two threads, because iPhones have two fast cores.
    init(model: URL, phonemeTokens: PhonemeTokens, threads: Int = 2) {
        self.model = model
        self.phonemeTokens = phonemeTokens
        self.threads = threads
    }

    /// Loads the model. The first call to `samples` does this too, but then someone is waiting.
    func prepare() throws {
        if session == nil { session = try SpeechSession(model: model, threads: threads) }
    }

    /// Frees the model's memory.
    func unload() { session = nil }

    /// One stretch of speech, as mono samples at `sampleRate`.
    func samples(for phonemes: String, voice: VoiceStyles, speed: Float = 1) throws -> [Float] {
        let tokens = try phonemeTokens.tokens(for: phonemes)
        try prepare()
        guard let session else { throw NaturalSpeechError.noRuntime }
        let samples = try session.run(
            tokens: tokens, style: voice.row(phonemeCount: tokens.count - 2), speed: speed)
        guard !samples.isEmpty, samples.allSatisfy(\.isFinite) else { throw NaturalSpeechError.badAudio }
        return samples
    }

    /// The same speech sentence by sentence, each as soon as it is ready. Stopping the loop that
    /// reads this stops the work after the sentence in progress.
    nonisolated func speech(
        for phonemes: String, voice: VoiceStyles, speed: Float = 1
    ) -> AsyncThrowingStream<[Float], any Error> {
        AsyncThrowingStream { stream in
            let work = Task {
                do {
                    for sentence in PhonemeTokens.sentences(in: phonemes) {
                        try Task.checkCancellation()
                        stream.yield(try await samples(for: sentence, voice: voice, speed: speed))
                    }
                    stream.finish()
                } catch {
                    stream.finish(throwing: error)
                }
            }
            stream.onTermination = { _ in work.cancel() }
        }
    }
}

#if canImport(SpeechRuntime)
/// Owns the C session and closes it when the last reference goes away.
private final class SpeechSession {
    private let handle: OpaquePointer

    init(model: URL, threads: Int) throws {
        handle = try Self.withMessage { message, size in
            speech_session_open(model.path, Int32(threads), message, size)
        }
    }

    deinit { speech_session_close(handle) }

    func run(tokens: [Int64], style: [Float], speed: Float) throws -> [Float] {
        var count = 0
        let samples = try Self.withMessage { message, size in
            var samples: UnsafeMutablePointer<Float>?
            let isDone = speech_session_run(
                handle, tokens, tokens.count, style, style.count, speed, &samples, &count, message, size)
            return isDone ? samples : nil
        }
        defer { speech_samples_free(samples) }
        return Array(UnsafeBufferPointer(start: samples, count: count))
    }

    /// Gives a C call somewhere to write its error, and throws that if the call returns nil.
    private static func withMessage<T>(_ call: (UnsafeMutablePointer<CChar>, Int) -> T?) throws -> T {
        try withUnsafeTemporaryAllocation(of: CChar.self, capacity: 512) { buffer in
            buffer.initialize(repeating: 0)
            guard let message = buffer.baseAddress else { throw NaturalSpeechError.runtime("no buffer") }
            guard let result = call(message, buffer.count) else {
                throw NaturalSpeechError.runtime(String(cString: message))
            }
            return result
        }
    }
}
#else
private final class SpeechSession {
    init(model: URL, threads: Int) throws { throw NaturalSpeechError.noRuntime }
    func run(tokens: [Int64], style: [Float], speed: Float) throws -> [Float] { throw NaturalSpeechError.noRuntime }
}
#endif
