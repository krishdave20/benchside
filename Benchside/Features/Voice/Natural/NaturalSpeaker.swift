import Foundation
import UIKit

/// Makes the sound for a line. A protocol, so that tests need no model.
protocol NaturalSpeechMaking: Sendable {
    /// Sentence by sentence, each as soon as it is ready.
    func speech(for text: String, in voice: NaturalVoice) async throws -> AsyncThrowingStream<[Float], any Error>
    /// Loads what the first line needs, before anyone waits for it.
    func prepare(_ voice: NaturalVoice) async throws
    /// Frees the memory. The next line loads everything again, in under half a second.
    func unload() async
}

/// Says lines in one of the voices that come with the app.
///
/// There is one for the whole app, because the model takes some 300 MB while it is loaded.
@MainActor final class NaturalSpeaker {
    static let shared = NaturalSpeaker(maker: BundledSpeech(), player: SamplePlayer())

    private let maker: any NaturalSpeechMaking
    private let player: any SamplePlaying
    private let rest: @Sendable () async -> Void
    private var current: (id: UUID, work: Task<Void, Never>, done: CheckedContinuation<Bool, Never>)?
    private var idle: Task<Void, Never>?
    private var warnings: Task<Void, Never>?

    /// `rest` is how long the model stays loaded after the last line.
    init(
        maker: any NaturalSpeechMaking, player: any SamplePlaying,
        rest: @escaping @Sendable () async -> Void = { try? await Task.sleep(for: .seconds(90)) }
    ) {
        self.maker = maker
        self.player = player
        self.rest = rest
        warnings = Task { [weak self] in
            for await _ in NotificationCenter.default.notifications(named: UIApplication.didReceiveMemoryWarningNotification).map({ _ in () }) {
                guard let self else { return }
                if self.current == nil { await self.maker.unload() }
            }
        }
    }

    deinit { warnings?.cancel() }

    /// If this fails, the line itself will too, and then a phone voice takes over.
    func getReady(for voice: NaturalVoice) {
        guard current == nil else { return }
        Task { [maker] in try? await maker.prepare(voice) }
        startResting()
    }

    /// Returns when the line has been said or `stop` was called. False if it could not be said to
    /// the end, so that another voice can say it, all of it: half a line may lack its number.
    func speak(_ text: String, in voice: NaturalVoice) async -> Bool {
        stop()
        idle?.cancel()
        let id = UUID()
        let isDone = await withCheckedContinuation { done in
            let work = Task { [maker, player] in
                do {
                    for try await samples in try await maker.speech(for: text, in: voice) {
                        // Stopped while this sentence was being made.
                        guard !Task.isCancelled else { return }
                        try await player.play(samples)
                        guard !Task.isCancelled else { return }
                    }
                    finish(id, true)
                } catch {
                    finish(id, false)
                }
            }
            current = (id, work, done)
        }
        if current == nil { startResting() }
        return isDone
    }

    /// Quiet at once, even while a sentence is still being made.
    func stop() {
        guard let current else { return }
        current.work.cancel()
        player.stop()
        finish(current.id, true)
    }

    private func finish(_ id: UUID, _ isDone: Bool) {
        guard let current, current.id == id else { return }
        self.current = nil
        current.done.resume(returning: isDone)
    }

    private func startResting() {
        idle?.cancel()
        idle = Task { [maker, rest] in
            await rest()
            if !Task.isCancelled { await maker.unload() }
        }
    }
}

/// The model and the words that come with the app. Nothing is read until the first line.
actor BundledSpeech: NaturalSpeechMaking {
    private var maker: NaturalSpeechMaker?
    private var words: [SpokenAccent: SpokenWords] = [:]
    private var styles: [NaturalVoice: VoiceStyles] = [:]

    func prepare(_ voice: NaturalVoice) async throws {
        try await load(voice).maker.prepare()
    }

    func speech(for text: String, in voice: NaturalVoice) async throws -> AsyncThrowingStream<[Float], any Error> {
        let (maker, words, style) = try load(voice)
        return maker.speech(for: words.line(for: text).phonemes, voice: style)
    }

    private func load(_ voice: NaturalVoice) throws -> (maker: NaturalSpeechMaker, words: SpokenWords, style: VoiceStyles) {
        let maker = try self.maker ?? NaturalSpeechMaker(
            model: Self.file(NaturalVoice.model), phonemeTokens: PhonemeTokens(tokenizerJSON: Data(contentsOf: Self.file(NaturalVoice.tokenizer))))
        self.maker = maker
        let words = try self.words[voice.accent] ?? SpokenWords(accent: voice.accent)
        self.words[voice.accent] = words
        let style = try styles[voice] ?? VoiceStyles(blending: voice.files.map { try VoiceStyles(data: Data(contentsOf: Self.file($0))) })
        styles[voice] = style
        return (maker, words, style)
    }

    func unload() async {
        words = [:]
        styles = [:]
        await maker?.unload()
    }

    private static func file(_ name: String) throws -> URL {
        guard let url = Bundle.main.url(forResource: name, withExtension: nil) else { throw NaturalSpeechError.noRuntime }
        return url
    }
}
