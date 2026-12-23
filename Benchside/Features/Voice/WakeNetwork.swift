import Accelerate
import Foundation

/// The small network that scores a second and a half of sound: two convolutions, an LSTM and
/// one output. `Tools/WakeWord` trains it, and `sound.py` there does the same sums.
struct WakeNetwork: Sendable {
    static let bands = 40
    static let frames = 150

    private struct Convolution {
        let weights: [Float]
        let bias: [Float]
        let inputs: Int
        let width = 5
        let stride = 2
    }

    private let first: Convolution
    private let second: Convolution
    private let fromSound: [Float]
    private let fromMemory: [Float]
    private let gateBias: [Float]
    private let answer: [Float]
    private let answerBias: Float
    private let size = 48

    /// Nil if the file does not hold exactly the numbers this network needs.
    init?(data: Data) {
        let shape = [32 * 40 * 5, 32, 48 * 32 * 5, 48, 192 * 48, 192 * 48, 192, 48, 1]
        guard data.count == shape.reduce(0, +) * 4 else { return nil }
        var numbers = [Float](repeating: 0, count: data.count / 4)
        _ = numbers.withUnsafeMutableBytes { data.copyBytes(to: $0) }
        var start = 0
        let parts = shape.map { count in
            defer { start += count }
            return Array(numbers[start..<start + count])
        }
        first = Convolution(weights: parts[0], bias: parts[1], inputs: 40)
        second = Convolution(weights: parts[2], bias: parts[3], inputs: 32)
        (fromSound, fromMemory, gateBias) = (parts[4], parts[5], parts[6])
        (answer, answerBias) = (parts[7], parts[8][0])
    }

    /// Above zero means the name is more likely than not. `loudness` has one row per band.
    func score(_ loudness: [[Float]]) -> Float {
        // Taking the average away makes a loud room and a quiet one look alike.
        let level = loudness.map { row in
            let mean = vDSP.mean(row)
            return row.map { ($0 - mean) * 0.25 }
        }
        let sounds = run(second, on: run(first, on: level))
        var memory = [Float](repeating: 0, count: size)
        var cell = memory
        for step in sounds[0].indices {
            remember(sounds.map { $0[step] }, &memory, &cell)
        }
        return vDSP.dot(answer, memory) + answerBias
    }

    /// Slides each filter along time, one row in and one row out per channel.
    private func run(_ layer: Convolution, on rows: [[Float]]) -> [[Float]] {
        let steps = (rows[0].count - layer.width) / layer.stride + 1
        return layer.bias.indices.map { output in
            var sum = [Float](repeating: layer.bias[output], count: steps)
            for (input, row) in rows.enumerated() {
                let start = (output * layer.inputs + input) * layer.width
                for step in 0..<steps {
                    for offset in 0..<layer.width {
                        sum[step] += layer.weights[start + offset] * row[step * layer.stride + offset]
                    }
                }
            }
            return sum.map { max(0, $0) }
        }
    }

    /// One LSTM step. The gates come in PyTorch's order: input, forget, cell, output.
    private func remember(_ sound: [Float], _ memory: inout [Float], _ cell: inout [Float]) {
        var gates = gateBias
        for gate in gates.indices {
            let row = gate * size..<(gate + 1) * size
            gates[gate] += vDSP.dot(fromSound[row], sound) + vDSP.dot(fromMemory[row], memory)
        }
        func sigmoid(_ x: Float) -> Float { 1 / (1 + exp(-x)) }
        for i in 0..<size {
            cell[i] = sigmoid(gates[size + i]) * cell[i] + sigmoid(gates[i]) * tanh(gates[2 * size + i])
            memory[i] = sigmoid(gates[3 * size + i]) * tanh(cell[i])
        }
    }
}
