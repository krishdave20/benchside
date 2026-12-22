import Foundation

@testable import Benchside

/// Neutral protocols. None of them is a real one.
enum ProtocolFixtures {
    static let start = Date(timeIntervalSinceReferenceDate: 800_000_000)

    static func at(_ seconds: Double) -> Date { start.addingTimeInterval(seconds) }

    static func content(_ names: [String] = ["Step A", "Step B", "Step C"]) -> ProtocolContent {
        ProtocolContent(name: "Example", steps: names.map { ProtocolStep(name: $0) })
    }

    static func saved(_ names: [String] = ["Step A", "Step B", "Step C"]) throws -> BenchProtocol {
        try BenchProtocol(content(names))
    }

    static func run(_ names: [String] = ["Step A", "Step B", "Step C"]) throws -> ProtocolRun {
        try ProtocolRun(of: saved(names), at: start)
    }

    static func minutes(_ value: Double) -> TimerProgram { .single(TimeSpan(value, .minutes)) }
}

extension ProtocolRun {
    var names: [String] { steps.map(\.step.name) }
}
