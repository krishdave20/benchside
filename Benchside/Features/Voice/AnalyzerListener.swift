import AVFoundation
import Speech
import os

/// Apple's newer speech models, which run on the phone and never on a server.
///
/// Two models listen together. Dictation is better at drug names, because it takes our list of
/// lab words. The other one, `SpeechTranscriber`, is better at units and in noise. The parser
/// then picks the guess that makes sense, in `GuessPicker.swift`.
@available(iOS 26.0, *)
@MainActor final class AnalyzerListener: SpeechListening {
    private let locale: Locale
    private let hasSpeechModel: Bool
    private let microphone = Microphone()
    /// The kind of sound the model wants. Set by `prepare`.
    private var format: AVAudioFormat?
    private var sound: AsyncStream<AnalyzerInput>.Continuation?
    private var work: Task<Void, Never>?
    private var stream: AsyncThrowingStream<Transcript, any Error>.Continuation?

    private init(locale: Locale, hasSpeechModel: Bool) {
        self.locale = locale
        self.hasSpeechModel = hasSpeechModel
    }

    /// Nil without the dictation model. Only models that are already on the phone count, because
    /// getting one would use the network.
    static func ifInstalled() async -> AnalyzerListener? {
        func isEnglish(_ locale: Locale) -> Bool {
            locale.identifier.replacing("-", with: "_").hasPrefix("en_US")
        }
        guard let locale = await DictationTranscriber.installedLocales.first(where: isEnglish) else { return nil }
        let hasSpeechModel = await SpeechTranscriber.installedLocales.contains(where: isEnglish)
        return AnalyzerListener(locale: locale, hasSpeechModel: hasSpeechModel)
    }

    var hasToAskPermission: Bool { Microphone.hasToAskPermission }

    func prepare() async -> ListenProblem? {
        if let problem = await Microphone.askPermission() { return problem }
        if format == nil {
            format = await SpeechAnalyzer.bestAvailableAudioFormat(
                compatibleWith: Self.makeTranscribers(locale, hasSpeechModel: hasSpeechModel).modules)
        }
        return format == nil ? .unavailable : nil
    }

    func listen(for phrases: [String], isHandsFree: Bool) -> AsyncThrowingStream<Transcript, any Error> {
        cancel()
        let (stream, continuation) = AsyncThrowingStream<Transcript, any Error>.makeStream()
        self.stream = continuation
        guard let format else {
            end(throwing: .unavailable)
            return stream
        }
        let (input, sound) = AsyncStream<AnalyzerInput>.makeStream()
        self.sound = sound
        var ear: NameEar?
        do throws(ListenProblem) {
            // The microphone opens first, so nothing said while the model starts is lost.
            try microphone.start(isHandsFree: isHandsFree, onInterruption: { [weak self] in self?.end(throwing: .stopped) }) {
                source throws(ListenProblem) in
                guard let converter = SoundConverter(from: source, to: format) else { throw .noMicrophone }
                ear = isHandsFree ? NameEar(source: source) : nil
                return { [ear] buffer in
                    ear?.hear(buffer)
                    converter.convert(buffer).map { _ = sound.yield(AnalyzerInput(buffer: $0)) }
                }
            }
            let transcribers = Self.makeTranscribers(locale, hasSpeechModel: hasSpeechModel)
            work = Task { [ear] in await Self.transcribe(input, with: transcribers, phrases, ear, into: continuation) }
        } catch {
            end(throwing: error)
        }
        return stream
    }

    func finish() {
        microphone.stop()
        // The end of the sound makes the model finish its last words.
        sound?.finish()
    }

    func cancel() { end(throwing: nil) }

    func release() { microphone.release() }

    private func end(throwing problem: ListenProblem?) {
        microphone.stop()
        sound?.finish()
        sound = nil
        work?.cancel()
        work = nil
        stream?.finish(throwing: problem)
        stream = nil
    }

    // MARK: Transcribing

    private typealias Output = AsyncThrowingStream<Transcript, any Error>.Continuation

    /// New ones are needed each time, because a finished one cannot be started again.
    private static func makeTranscribers(_ locale: Locale, hasSpeechModel: Bool) -> Transcribers {
        Transcribers(
            // No punctuation: it writes a full stop in "one. 5", which splits the number.
            dictation: DictationTranscriber(
                locale: locale, contentHints: [.shortForm], transcriptionOptions: [],
                reportingOptions: [.volatileResults, .alternativeTranscriptions], attributeOptions: []),
            speech: hasSpeechModel
                ? SpeechTranscriber(
                    locale: locale, transcriptionOptions: [],
                    reportingOptions: [.volatileResults, .alternativeTranscriptions], attributeOptions: []) : nil)
    }

    private nonisolated static func transcribe(
        _ input: AsyncStream<AnalyzerInput>, with transcribers: Transcribers, _ phrases: [String],
        _ ear: NameEar?, into stream: Output
    ) async {
        let analyzer = SpeechAnalyzer(modules: transcribers.modules)
        let heard = OSAllocatedUnfairLock(initialState: HeardByBoth())
        /// Notes one result and passes on what both models have so far.
        @Sendable func add(_ guesses: [AttributedString], isSettled: Bool, to model: HeardByBoth.Model) {
            let words = guesses.map { String($0.characters) }
            let transcript = heard.withLock { heard in
                heard.add(words, isSettled: isSettled, to: model)
                return heard.transcript(isFinal: false, hasName: ear?.hasHeardName ?? false)
            }
            stream.yield(transcript)
        }
        do {
            let context = AnalysisContext()
            context.contextualStrings[.general] = phrases
            try await analyzer.setContext(context)
            // Results arrive while the sound is still coming in, so these run side by side.
            async let dictation: Void = {
                for try await result in transcribers.dictation.results {
                    add(result.alternatives, isSettled: result.isFinal, to: .dictation)
                }
            }()
            async let speech: Void = {
                guard let speech = transcribers.speech else { return }
                for try await result in speech.results { add(result.alternatives, isSettled: result.isFinal, to: .speech) }
            }()
            if let end = try await analyzer.analyzeSequence(input) {
                try await analyzer.finalizeAndFinish(through: end)
            } else {
                await analyzer.cancelAndFinishNow()
            }
            _ = try await (dictation, speech)
            let transcript = heard.withLock { $0.transcript(isFinal: true, hasName: ear?.hasHeardName ?? false) }
            if transcript.text.isEmpty {
                stream.finish(throwing: ListenProblem.noSpeech)
            } else {
                stream.yield(transcript)
                stream.finish()
            }
        } catch {
            await analyzer.cancelAndFinishNow()
            stream.finish(throwing: ListenProblem.stopped)
        }
    }
}

/// Apple's two models. They hear the same sound and make different mistakes.
@available(iOS 26.0, *)
private struct Transcribers: Sendable {
    let dictation: DictationTranscriber
    let speech: SpeechTranscriber?

    var modules: [any SpeechModule] { [dictation] + (speech.map { [$0] } ?? []) }
}
