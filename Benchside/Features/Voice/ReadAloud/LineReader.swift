import Foundation
import Observation

/// Listens to one line at a time. Every line can be read again or skipped, and leaving loses nothing.
@MainActor @Observable final class LineReader {
    enum State: Equatable {
        case ready
        case opening
        /// The words so far.
        case listening(String)
        case heard(LineResult, words: String)
        case problem(ListenProblem)
    }

    private(set) var state = State.ready
    private(set) var line: String?
    var place = LineReading.Place.quiet { didSet { if place != oldValue { restart() } } }

    let book: ReadingBook
    let parser: IntentParser
    /// The same names and lab words as for a real request, or the score would say something else.
    private let names: [String]
    private let phrases: [String]
    @ObservationIgnored private let listener: any SpeechListening
    @ObservationIgnored private let wait: @MainActor (Wait) async -> Void
    @ObservationIgnored private var skipped: Set<String> = []
    @ObservationIgnored private var work: Task<Void, Never>?
    @ObservationIgnored private var timer: Task<Void, Never>?

    init(
        book: ReadingBook, parser: IntentParser, listener: any SpeechListening, phrases: [String], names: [String] = [],
        wait: @escaping @MainActor (Wait) async -> Void = { try? await Task.sleep(for: $0.duration) }
    ) {
        self.book = book
        self.parser = parser
        self.listener = listener
        self.phrases = phrases
        self.names = names
        self.wait = wait
        line = firstUnread
    }

    var isBusy: Bool {
        switch state {
        case .opening, .listening: true
        default: false
        }
    }

    /// Where the line is in the list, from 1.
    var number: Int? { line.flatMap(ReadingLines.all.firstIndex).map { $0 + 1 } }
    var hasSkipped: Bool { !skipped.isEmpty }
    func score(in place: LineReading.Place) -> ReadingScore { book.score(in: place, by: parser, names: names) }

    private var firstUnread: String? {
        ReadingLines.all.first { !skipped.contains($0) && book.reading(of: $0, in: place) == nil }
    }

    // MARK: What the person does

    /// Starts, or reads the same line again.
    func read() {
        guard !isBusy, let line else { return }
        state = .opening
        work = Task { await listen(to: line) }
    }

    /// The person is done talking and doesn't want to wait for the pause.
    func finish() {
        guard case .listening = state else { return }
        listener.finish()
        startTimer(.finalTranscript) { $0.listener.cancel() }
    }

    /// Closes the microphone and keeps nothing of this try.
    func stop() {
        work?.cancel()
        timer?.cancel()
        work = nil
        if isBusy { state = .ready }
        listener.cancel()
        listener.release()
    }

    func next() {
        guard !isBusy else { return }
        (state, line) = (.ready, firstUnread)
    }

    func skip() {
        stop()
        if let line { skipped.insert(line) }
        (state, line) = (.ready, firstUnread)
    }

    func bringBackSkipped() { restart() }

    func forgetAll() {
        stop()
        book.forgetAll()
        restart()
    }

    private func restart() {
        stop()
        skipped = []
        (state, line) = (.ready, firstUnread)
    }

    // MARK: Listening

    private func listen(to line: String) async {
        if let problem = await listener.prepare() {
            if !Task.isCancelled { state = .problem(problem) }
            return
        }
        guard !Task.isCancelled else { return }
        state = .listening("")
        startTimer(.noSpeech) { $0.listener.cancel() }
        var last: Transcript?
        do {
            for try await transcript in listener.listen(for: phrases + names, isHandsFree: false) {
                guard !Task.isCancelled else { return }
                if !transcript.text.isEmpty, transcript.text != last?.text {
                    state = .listening(transcript.text)
                    startTimer(.silence) { $0.finish() }
                }
                if !transcript.text.isEmpty { last = transcript }
                if transcript.isFinal { break }
            }
        } catch {
            guard !Task.isCancelled else { return }
            let problem = error as? ListenProblem ?? .stopped
            if problem != .noSpeech || last == nil { return end(.problem(problem)) }
        }
        guard !Task.isCancelled else { return }
        guard let last else { return end(.problem(.noSpeech)) }
        let reading = LineReading(line: line, place: place, heard: last.readings)
        book.keep(reading)
        end(.heard(parser.check(line, heard: reading.heard, names: names), words: last.text))
    }

    private func end(_ state: State) {
        timer?.cancel()
        listener.release()
        self.state = state
    }

    private func startTimer(_ kind: Wait, then action: @escaping @MainActor (LineReader) -> Void) {
        timer?.cancel()
        timer = Task { [weak self, wait] in
            await wait(kind)
            guard !Task.isCancelled, let self else { return }
            action(self)
        }
    }
}
