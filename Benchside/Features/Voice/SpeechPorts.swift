import Foundation

// The edges of the voice code. `VoiceFlow` only knows these protocols, so tests can feed in
// transcripts and the real microphone code stays small.

struct Transcript: Equatable, Sendable {
    let text: String
    let isFinal: Bool
    /// The name spotter heard "Hey Erlen" in this sound, whatever the recognizer wrote for it.
    var hasName = false
    /// Everything the recognizers thought it could be, best first. Empty means only `text`.
    var guesses: [String] = []
    /// The same guesses for each recognizer, if there was more than one.
    var hearings: [[String]] = []

    /// One list for each recognizer, best first.
    var readings: [[String]] { !hearings.isEmpty ? hearings : [guesses.isEmpty ? [text] : guesses] }
}

enum ListenProblem: String, Error, CaseIterable, Sendable {
    case noSpeech
    case microphoneOff, speechOff, restricted
    /// The phone has no offline model. The app never falls back to a server.
    case notOnDevice
    case unavailable, noMicrophone, stopped

    var isFixedInSettings: Bool { self == .microphoneOff || self == .speechOff }
}

@MainActor protocol SpeechListening: AnyObject {
    /// True until the system has asked for both permissions once.
    var hasToAskPermission: Bool { get }
    /// Asks for permission if needed. Returns what is in the way.
    func prepare() async -> ListenProblem?
    /// Partial transcripts, then a final one. Throws a `ListenProblem`. `isHandsFree` leaves
    /// other sound on the phone at its normal volume, because it may go on for hours.
    func listen(for phrases: [String], isHandsFree: Bool) -> AsyncThrowingStream<Transcript, any Error>
    /// No more audio. The final transcript still comes.
    func finish()
    /// Stop now and end the stream.
    func cancel()
    /// Gives the audio hardware back, so music can resume.
    func release()
}

@MainActor protocol Speaking: AnyObject {
    /// Returns when the text has been said, or when `stop` is called.
    func speak(_ text: String) async
    func stop()
    /// Someone has begun to talk, so an answer is likely soon.
    func getReady()
}

extension Speaking {
    func getReady() {}
}

/// The waits in the flow. The lengths are this app's choices, not published values.
enum Wait: CaseIterable, Sendable {
    /// Nothing said at all.
    case noSpeech
    /// A pause after some words, taken as the end.
    case silence
    /// The same during a brain dump, where people stop to think.
    case thinking
    /// The same after something that is complete, such as "next step".
    case quick
    /// Nothing more said after an answer.
    case followUp
    /// The recognizer finishing its last transcript.
    case finalTranscript
    /// Apple's documentation says to plan for a limit of one minute.
    case longest
    /// The language model working out what was meant. After this the rules answer alone.
    case understanding
    /// The language model finding something to say in a chat.
    case talking
    /// Before the microphone is tried again, so a fault cannot turn into a busy loop.
    case reopen

    var duration: Duration {
        switch self {
        case .noSpeech: .seconds(8)
        case .silence: .seconds(1.5)
        case .thinking: .seconds(4)
        case .quick: .seconds(0.7)
        case .followUp: .seconds(6)
        case .finalTranscript: .seconds(3)
        case .longest: .seconds(55)
        case .understanding: .seconds(5)
        case .talking: .seconds(9)
        case .reopen: .seconds(0.5)
        }
    }
}
