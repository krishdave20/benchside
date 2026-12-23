import AVFoundation

/// Changes sound from the microphone into the kind the model wants.
///
/// `@unchecked Sendable` is a promise that only one thread uses it. That holds, because only
/// the audio thread calls `convert`.
final class SoundConverter: @unchecked Sendable {
    private let converter: AVAudioConverter
    private let format: AVAudioFormat

    init?(from source: AVAudioFormat, to format: AVAudioFormat) {
        guard let converter = AVAudioConverter(from: source, to: format) else { return nil }
        // Keeps the first moments of sound in time with the rest.
        converter.primeMethod = .none
        self.converter = converter
        self.format = format
    }

    func convert(_ buffer: AVAudioPCMBuffer) -> AVAudioPCMBuffer? {
        let length = (Double(buffer.frameLength) * format.sampleRate / buffer.format.sampleRate).rounded(.up)
        guard length > 0, let output = AVAudioPCMBuffer(pcmFormat: format, frameCapacity: AVAudioFrameCount(length) + 16)
        else { return nil }
        // The converter asks for sound until it is told there is no more for now.
        nonisolated(unsafe) var next: AVAudioPCMBuffer? = buffer
        var error: NSError?
        converter.convert(to: output, error: &error) { _, status in
            defer { next = nil }
            status.pointee = next == nil ? .noDataNow : .haveData
            return next
        }
        return error == nil && output.frameLength > 0 ? output : nil
    }
}
