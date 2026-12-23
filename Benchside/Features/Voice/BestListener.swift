import Foundation

/// Uses the best recognizer that is already on the phone. All of them work without a network.
@MainActor final class BestListener: SpeechListening {
    private var listener: any SpeechListening = OnDeviceListener()
    private var hasChosen = false

    var hasToAskPermission: Bool { listener.hasToAskPermission }

    func prepare() async -> ListenProblem? {
        await choose()
        return await listener.prepare()
    }

    func listen(for phrases: [String], isHandsFree: Bool) -> AsyncThrowingStream<Transcript, any Error> {
        listener.listen(for: phrases, isHandsFree: isHandsFree)
    }

    func finish() { listener.finish() }
    func cancel() { listener.cancel() }
    func release() { listener.release() }

    private func choose() async {
        guard !hasChosen else { return }
        hasChosen = true
        guard #available(iOS 26.0, *), let newer = await AnalyzerListener.ifInstalled() else { return }
        listener = newer
    }
}
