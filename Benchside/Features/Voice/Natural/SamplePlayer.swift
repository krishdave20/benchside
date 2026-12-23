import AVFAudio

/// Plays samples made on the phone.
@MainActor protocol SamplePlaying: AnyObject {
    /// Returns when all of it has been heard or `stop` was called.
    func play(_ samples: [Float]) async throws
    func stop()
}

/// Uses the app's audio session as it is, like the system voice does, so whoever set it up for
/// talking, for headphones or for a sample keeps it.
@MainActor final class SamplePlayer: NSObject, SamplePlaying, AVAudioPlayerDelegate {
    private var current: (player: AVAudioPlayer, done: CheckedContinuation<Bool, Never>)?

    func play(_ samples: [Float]) async throws {
        stop()
        let player = try AVAudioPlayer(data: WaveFile.data(samples, rate: Int(NaturalSpeechMaker.sampleRate)))
        player.delegate = self
        let wasHeard = await withCheckedContinuation { done in
            current = (player, done)
            if !player.play() { finish(false) }
        }
        if !wasHeard { throw NaturalSpeechError.badAudio }
    }

    func stop() {
        current?.player.stop()
        finish(true)
    }

    private func finish(_ wasHeard: Bool) {
        guard let current else { return }
        self.current = nil
        current.done.resume(returning: wasHeard)
    }

    // The system may call these on any thread, so each one hops to the main actor with only an
    // identifier, which is safe to pass between threads.
    nonisolated func audioPlayerDidFinishPlaying(_ player: AVAudioPlayer, successfully isWhole: Bool) {
        ended(ObjectIdentifier(player), isWhole)
    }

    nonisolated func audioPlayerDecodeErrorDidOccur(_ player: AVAudioPlayer, error: (any Error)?) {
        ended(ObjectIdentifier(player), false)
    }

    private nonisolated func ended(_ id: ObjectIdentifier, _ isWhole: Bool) {
        Task { @MainActor in
            if let current, ObjectIdentifier(current.player) == id { finish(isWhole) }
        }
    }
}

/// A sound file in memory: 16-bit samples, one channel.
enum WaveFile {
    static func data(_ samples: [Float], rate: Int) -> Data {
        var data = Data(capacity: 44 + samples.count * 2)
        func add(_ value: some FixedWidthInteger) { withUnsafeBytes(of: value.littleEndian) { data.append(contentsOf: $0) } }
        data.append(contentsOf: "RIFF".utf8)
        add(UInt32(36 + samples.count * 2))
        data.append(contentsOf: "WAVEfmt ".utf8)
        add(UInt32(16))
        add(UInt16(1))
        add(UInt16(1))
        add(UInt32(rate))
        add(UInt32(rate * 2))
        add(UInt16(2))
        add(UInt16(16))
        data.append(contentsOf: "data".utf8)
        add(UInt32(samples.count * 2))
        // The model goes a little over 1 now and then. Without the limits that would wrap around and crack.
        for sample in samples { add(Int16(max(-1, min(1, sample)) * Float(Int16.max))) }
        return data
    }
}
