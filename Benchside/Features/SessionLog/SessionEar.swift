import Foundation

/// Listening for the name during a session. Starting a session turns it on, once the person has said
/// that is fine, and ending the session turns off only what the start turned on.
@MainActor struct SessionEar {
    enum Wish: String {
        case unasked, yes, no
        static let key = "sessionEar"
    }

    private static let turnedOnKey = "handsFreeFromSession"
    /// The session that is muted, so closing the app does not open the microphone again.
    private static let mutedKey = "sessionMuted"

    let flow: VoiceFlow
    var defaults = UserDefaults.standard

    var wish: Wish { defaults.string(forKey: Wish.key).flatMap(Wish.init) ?? .unasked }

    /// True if it has to be explained first. The microphone is still off then.
    func start() -> Bool {
        flow.setMuted(false)
        switch wish {
        case .unasked: return true
        case .no: return false
        case .yes:
            turnOn()
            return false
        }
    }

    func answer(_ wish: Wish) { defaults.set(wish.rawValue, forKey: Wish.key) }

    /// After the explanation has closed.
    func explained() { if wish == .yes { turnOn() } }

    func end() {
        flow.setMuted(false)
        guard defaults.bool(forKey: Self.turnedOnKey) else { return }
        defaults.set(false, forKey: Self.turnedOnKey)
        flow.setHandsFree(false)
    }

    /// Call at launch, before anything may listen.
    func restore(in session: UUID?) {
        if let session, defaults.string(forKey: Self.mutedKey) == session.uuidString { flow.setMuted(true) }
    }

    func muteChanged(in session: UUID?) {
        defaults.set(flow.isMuted ? session?.uuidString : nil, forKey: Self.mutedKey)
    }

    /// Turning hands-free off takes the mute with it. Otherwise turning it on again would do nothing.
    func handsFreeChanged() { if !flow.isHandsFree { flow.setMuted(false) } }

    private func turnOn() {
        guard !flow.isHandsFree else { return }
        defaults.set(true, forKey: Self.turnedOnKey)
        flow.setHandsFree(true)
    }
}

/// What the strip says. "Listening" only while that is true.
enum EarState: String, CaseIterable {
    case waiting, hearing, speaking, starting, muted, paused

    @MainActor init(_ flow: VoiceFlow) {
        self = switch flow.activity {
        case .listening: .hearing
        case .speaking: .speaking
        case .preparing: .starting
        case .waiting: .waiting
        case .still: flow.isMuted ? .muted : .paused
        }
    }

    var symbol: String {
        switch self {
        case .waiting: "ear.fill"
        case .hearing: "waveform"
        case .speaking: "speaker.wave.2.fill"
        case .starting: "ellipsis"
        case .muted: "mic.slash.fill"
        case .paused: "pause.fill"
        }
    }
}
