import Accelerate
import Foundation

/// Listens for the sound of "Hey Erlen" in 16 kHz audio. It keeps the last second and a half
/// as loudness values, never as sound, and nothing is written down.
struct WakeSpotter {
    static let sampleRate = 16_000.0
    /// Out of 1. Chosen from the scores `train.py` prints for voices it was not trained on.
    static let threshold: Float = 0.9

    private static let frame = 400
    private static let hop = 160
    private static let size = 512
    /// New frames between two answers, which makes ten answers a second.
    private static let stride = 10

    private let network: WakeNetwork
    private let transform: vDSP.DiscreteFourierTransform<Float>
    private let window: [Float]
    private let filters: [[Float]]
    private var samples: [Float] = []
    private var loudness: [[Float]]
    private var framesSinceAnswer = 0
    private var wasLikely = false

    init?(network: WakeNetwork) {
        guard
            let transform = try? vDSP.DiscreteFourierTransform(
                previous: nil, count: Self.size, direction: .forward, transformType: .complexComplex, ofType: Float.self)
        else { return nil }
        self.network = network
        self.transform = transform
        window = (0..<Self.frame).map { Float(0.5 - 0.5 * cos(2 * Double.pi * Double($0) / Double(Self.frame))) }
        filters = Self.makeFilters()
        let silence = [Float](repeating: log(1e-6), count: WakeNetwork.frames)
        loudness = Array(repeating: silence, count: WakeNetwork.bands)
    }

    /// The network that ships with the app.
    static func bundled() -> WakeSpotter? {
        guard let url = Bundle.main.url(forResource: "WakeSpotter", withExtension: "weights"),
            let data = try? Data(contentsOf: url)
        else { return nil }
        return WakeNetwork(data: data).flatMap(WakeSpotter.init)
    }

    /// True when the name was just said. Two answers in a row have to agree.
    mutating func hear(_ sound: [Float]) -> Bool {
        samples += sound
        var start = 0
        var isCalled = false
        while start + Self.frame <= samples.count {
            add(samples[start..<start + Self.frame])
            start += Self.hop
            framesSinceAnswer += 1
            guard framesSinceAnswer == Self.stride else { continue }
            framesSinceAnswer = 0
            let isLikely = likelihood > Self.threshold
            isCalled = isCalled || isLikely && wasLikely
            wasLikely = isLikely
        }
        samples.removeFirst(start)
        return isCalled
    }

    /// How sure the network is that the last thing said was the name, from 0 to 1.
    var likelihood: Float { 1 / (1 + exp(-score)) }

    /// The network's own number, before it is squeezed into 0 to 1.
    var score: Float { network.score(loudness) }

    // MARK: From sound to loudness

    private mutating func add(_ frame: ArraySlice<Float>) {
        let real = vDSP.multiply(frame, window) + [Float](repeating: 0, count: Self.size - Self.frame)
        let wave = transform.transform(real: real, imaginary: [Float](repeating: 0, count: Self.size))
        let half = 0...Self.size / 2
        let power = vDSP.add(vDSP.square(wave.real[half]), vDSP.square(wave.imaginary[half]))
        for band in filters.indices {
            loudness[band].removeFirst()
            loudness[band].append(log(vDSP.dot(filters[band], power) + 1e-6))
        }
    }

    /// Triangles spaced evenly on the mel scale, which follows how people hear pitch.
    private static func makeFilters() -> [[Float]] {
        func mel(_ hertz: Double) -> Double { 2595 * log10(1 + hertz / 700) }
        let (low, high) = (mel(80), mel(7600))
        let edges = (0..<WakeNetwork.bands + 2).map { index in
            700 * (pow(10, (low + (high - low) * Double(index) / Double(WakeNetwork.bands + 1)) / 2595) - 1)
        }
        return (0..<WakeNetwork.bands).map { band in
            (0...size / 2).map { bin in
                let hertz = Double(bin) * sampleRate / Double(size)
                let rise = (hertz - edges[band]) / (edges[band + 1] - edges[band])
                let fall = (edges[band + 2] - hertz) / (edges[band + 2] - edges[band + 1])
                return Float(max(0, min(rise, fall)))
            }
        }
    }
}
