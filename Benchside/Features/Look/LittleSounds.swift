import AudioToolbox
import Foundation

/// Tiny noises for poking the flask and for the games. Off at first, because a lab is a shared room.
///
/// They are worked out here, so there are no sound files. They are played as system sounds, which stay
/// quiet when the phone is on silent, leave music alone and never touch the microphone.
enum LittleSounds: String, CaseIterable {
    case pop, plink, ding

    static let key = "littleSounds"
    @MainActor private static var ids: [LittleSounds: SystemSoundID] = [:]

    @MainActor func play() {
        guard UserDefaults.standard.bool(forKey: Self.key) else { return }
        if let id = Self.ids[self] { return AudioServicesPlaySystemSound(id) }
        let file = FileManager.default.temporaryDirectory.appending(path: "erlen-\(rawValue).wav")
        var id: SystemSoundID = 0
        guard (try? wave.write(to: file)) != nil,
            AudioServicesCreateSystemSoundID(file as CFURL, &id) == kAudioServicesNoError else { return }
        Self.ids[self] = id
        AudioServicesPlaySystemSound(id)
    }

    private static let rate = 22_050.0

    /// The pitch at the start and the end, in hertz, and the length in seconds.
    private var shape: (from: Double, to: Double, length: Double) {
        switch self {
        case .pop: (260, 620, 0.09)
        case .plink: (1500, 900, 0.16)
        case .ding: (1320, 1320, 0.7)
        }
    }

    /// A WAV file: a header of 44 bytes, then one 16-bit number for each moment.
    var wave: Data {
        let (from, to, length) = shape
        let count = Int(length * Self.rate)
        var turn = 0.0
        let samples = (0..<count).map { index -> Int16 in
            let along = Double(index) / Double(count)
            turn += (from + (to - from) * along) / Self.rate * 2 * .pi
            // In quickly, out slowly, so it does not click.
            let loudness = min(1, along * 30) * exp(-5 * along) * (1 - along)
            return Int16((sin(turn) + 0.3 * sin(2 * turn)) / 1.3 * loudness * 0.5 * Double(Int16.max))
        }
        var data = Data()
        func add<Number: FixedWidthInteger>(_ number: Number) { withUnsafeBytes(of: number.littleEndian) { data.append(contentsOf: $0) } }
        data.append(contentsOf: Array("RIFF".utf8))
        add(UInt32(36 + count * 2))
        data.append(contentsOf: Array("WAVEfmt ".utf8))
        add(UInt32(16)); add(UInt16(1)); add(UInt16(1))
        add(UInt32(Self.rate)); add(UInt32(Self.rate * 2)); add(UInt16(2)); add(UInt16(16))
        data.append(contentsOf: Array("data".utf8))
        add(UInt32(count * 2))
        samples.forEach { add($0) }
        return data
    }
}
