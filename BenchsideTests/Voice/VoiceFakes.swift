import Testing

@testable import Benchside

/// Lets other tasks run until `condition` is true, and fails the test if it never is.
@MainActor func until(
    sourceLocation: SourceLocation = #_sourceLocation, _ condition: () -> Bool
) async {
    for _ in 0..<2000 {
        if condition() { return }
        await Task.yield()
    }
    Issue.record("never happened", sourceLocation: sourceLocation)
}

/// Gives anything that might wrongly happen the time to happen.
@MainActor func settle() async {
    for _ in 0..<200 { await Task.yield() }
}

@MainActor final class FakeListener: SpeechListening {
    var hasToAskPermission = false
    var problem: ListenProblem?
    private(set) var preparations = 0
    private(set) var openings = 0
    private(set) var isFinishing = false
    private(set) var phrases: [String] = []
    private(set) var isHandsFree = false
    private var stream: AsyncThrowingStream<Transcript, any Error>.Continuation?

    var isOpen: Bool { stream != nil }

    func prepare() async -> ListenProblem? {
        preparations += 1
        return problem
    }

    func listen(for phrases: [String], isHandsFree: Bool) -> AsyncThrowingStream<Transcript, any Error> {
        self.phrases = phrases
        self.isHandsFree = isHandsFree
        openings += 1
        isFinishing = false
        let (stream, continuation) = AsyncThrowingStream<Transcript, any Error>.makeStream()
        self.stream = continuation
        return stream
    }

    func hear(_ text: String, isFinal: Bool, hasName: Bool = false, guesses: [String] = [], hearings: [[String]] = []) {
        stream?.yield(Transcript(text: text, isFinal: isFinal, hasName: hasName, guesses: guesses, hearings: hearings))
        if isFinal { cancel() }
    }

    func fail(_ problem: ListenProblem) {
        stream?.finish(throwing: problem)
        stream = nil
    }

    func finish() { isFinishing = true }

    func cancel() {
        stream?.finish()
        stream = nil
    }

    func release() {}
}

@MainActor final class FakeSpeaker: Speaking {
    private(set) var said: [String] = []
    /// When true, speech lasts until `stop`.
    var isSlow = false
    private var done: CheckedContinuation<Void, Never>?

    func speak(_ text: String) async {
        said.append(text)
        if isSlow { await withCheckedContinuation { done = $0 } }
    }

    func stop() {
        done?.resume()
        done = nil
    }
}

/// Waits last until the test fires them, so no test depends on real time.
@MainActor final class FakeClock {
    private var waiting: [(kind: Wait, done: CheckedContinuation<Void, Never>)] = []

    func wait(_ kind: Wait) async {
        await withCheckedContinuation { waiting.append((kind, $0)) }
    }

    func count(_ kind: Wait) -> Int { waiting.count { $0.kind == kind } }

    /// Only the one that has waited longest.
    func fireFirst(_ kind: Wait) async {
        await until { isWaiting(kind) }
        guard let index = waiting.firstIndex(where: { $0.kind == kind }) else { return }
        waiting.remove(at: index).done.resume()
    }

    func isWaiting(_ kind: Wait) -> Bool { waiting.contains { $0.kind == kind } }

    /// Fails the test if nothing is waiting, so a test cannot pass by firing too early.
    func fire(_ kind: Wait, sourceLocation: SourceLocation = #_sourceLocation) async {
        await until(sourceLocation: sourceLocation) { isWaiting(kind) }
        let due = waiting.filter { $0.kind == kind }
        waiting.removeAll { $0.kind == kind }
        due.forEach { $0.done.resume() }
    }

    // Swift warns if a continuation is dropped without being resumed.
    isolated deinit { waiting.forEach { $0.done.resume() } }
}

@MainActor final class FakeInterpreter: Interpreting {
    var answers: [String: String] = [:]
    /// When true, the answer never comes.
    var isSlow = false
    private(set) var asked: [String] = []
    /// Which sentence to point at, by the question.
    var picks: [String: Int] = [:]
    private(set) var askedAbout: [String] = []

    func warmUp() async {}

    func sentence(answering question: String, among sentences: [String]) async -> Int? {
        askedAbout.append(question)
        return picks[question]
    }

    func command(for transcript: String) async -> String? {
        asked.append(transcript)
        while isSlow, !Task.isCancelled { await Task.yield() }
        return answers[transcript]
    }
}

@MainActor final class FakeTalker: Talking {
    var answers: [String: String] = [:]
    /// When true, the answer never comes.
    var isSlow = false
    private(set) var asked: [String] = []
    private(set) var scene: [String] = []
    private(set) var earlier: [TalkGuide.Turn] = []

    func warmUp() async {}

    func answer(_ said: String, scene: [String], earlier: [TalkGuide.Turn], isFunny: Bool) async -> String? {
        asked.append(said)
        (self.scene, self.earlier) = (scene, earlier)
        while isSlow, !Task.isCancelled { await Task.yield() }
        return answers[said]
    }
}
