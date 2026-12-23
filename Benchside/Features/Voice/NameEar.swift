import AVFoundation
import os

/// Runs the name spotter next to the recognizer, on its own queue so the audio thread never
/// waits. It remembers one thing: whether the name was heard.
final class NameEar: Sendable {
    private let queue = DispatchQueue(label: "NameEar", qos: .userInitiated)
    private let spotter: OSAllocatedUnfairLock<WakeSpotter>
    private let hasHeard = OSAllocatedUnfairLock(initialState: false)
    private let converter: SoundConverter

    /// Nil if this sound cannot be read, and then the recognizer works alone.
    init?(source: AVAudioFormat) {
        guard let format = AVAudioFormat(standardFormatWithSampleRate: WakeSpotter.sampleRate, channels: 1),
            let converter = SoundConverter(from: source, to: format), let spotter = WakeSpotter.bundled()
        else { return nil }
        self.converter = converter
        self.spotter = OSAllocatedUnfairLock(uncheckedState: spotter)
    }

    var hasHeardName: Bool { hasHeard.withLock { $0 } }

    /// Called on the audio thread.
    func hear(_ buffer: AVAudioPCMBuffer) {
        guard let sound = converter.convert(buffer), let channel = sound.floatChannelData?[0] else { return }
        let samples = Array(UnsafeBufferPointer(start: channel, count: Int(sound.frameLength)))
        queue.async { [spotter, hasHeard] in
            if spotter.withLock({ $0.hear(samples) }) { hasHeard.withLock { $0 = true } }
        }
    }
}
