import Foundation
import Lexicon
import Testing

@testable import Benchside

/// One line of a fixture file: what was said, and what the parser should make of it.
struct PhraseFixture: Decodable, CustomTestStringConvertible, Sendable {
    let phrase: String
    let intent: String
    let expect: [String: String]
    let confidence: String?
    let missing: [String]?
    let issue: String?

    var testDescription: String { phrase }

    static func load(_ name: String) throws -> [PhraseFixture] {
        // The path works for `swift test` and the simulator. The bundle covers a real device.
        let beside = URL(filePath: #filePath).deletingLastPathComponent()
            .appending(path: "../Fixtures/\(name).json").standardized
        let bundled = Bundle(for: BundleMarker.self).url(forResource: name, withExtension: "json")
        let data = try Data(contentsOf: bundled ?? beside)
        return try JSONDecoder().decode([PhraseFixture].self, from: data)
    }

    /// Everything that differs between the fixture and the result. Empty means a match.
    func problems(with result: ParsedIntent) -> [String] {
        var problems: [String] = []
        let actual = Summary(result.intent)
        if actual.intent != intent { return ["intent \(actual.intent), not \(intent): \(actual.values)"] }
        for (key, wanted) in expect where !actual.matches(key, wanted) {
            problems.append("\(key) is \(actual.values[key] ?? actual.describe(key)), not \(wanted)")
        }
        let extra = actual.allKeys.subtracting(expect.keys)
        if !extra.isEmpty { problems.append("unexpected \(extra.sorted())") }
        if Set(actual.missing) != Set(missing ?? []) {
            problems.append("missing \(actual.missing), not \(missing ?? [])")
        }
        if let confidence, result.confidence.rawValue != confidence {
            problems.append("confidence \(result.confidence.rawValue), not \(confidence): \(result.issues)")
        }
        if let issue, !result.issues.contains(where: { $0.name == issue }) {
            problems.append("no \(issue) in \(result.issues)")
        }
        return problems
    }
}

private final class BundleMarker {}

extension ParseIssue {
    /// The case name, such as "ambiguousUnit".
    var name: String {
        String("\(self)".prefix { $0 != "(" })
    }
}

/// An intent flattened to strings, so that it can be compared with JSON.
struct Summary {
    var intent = ""
    var values: [String: String] = [:]
    var known: [RecordedItem] = []
    var missing: [String] = []

    var allKeys: Set<String> { Set(values.keys).union(known.map(\.field.rawValue)) }

    init(_ parsed: Intent) {
        switch parsed {
        case .startTimer(let program):
            intent = "startTimer"
            values["program"] = program.stages.map { stage in
                let steps = stage.steps.map { step in
                    let degrees = step.temperature.map { number($0.value(in: .celsius)) } ?? "?"
                    return step.duration.map { "\(degrees) for \(seconds($0))" } ?? "\(degrees) hold"
                }
                return "\(stage.repeats) x (\(steps.joined(separator: ", ")))"
            }.joined(separator: "; ")
        case .startNamedTimer(let name, let duration):
            intent = "startNamedTimer"
            values["name"] = name
            values["duration"] = duration.map(seconds)
        case .calculate(let request):
            intent = "calculate"
            values["kind"] = request.kind.rawValue
            values["reagent"] = request.reagent?.canonical
            known = request.known
            missing = request.missing.map(\.name)
        case .note(let text): intent = "note"; values["text"] = text
        case .jot(let kind, let text): intent = "jot"; values["for"] = kind.rawValue; values["text"] = text
        case .lookUp(let question):
            intent = "lookUp"
            values["subject"] = question.subject
            values["wanted"] = question.wanted?.rawValue
        case .startTimers: intent = "startTimers"
        case .day: intent = "day"
        case .open: intent = "open"
        case .readQuestions: intent = "readQuestions"
        case .correct(let text): intent = "correct"; values["text"] = text
        case .command(let command): intent = "command"; values["command"] = command.rawValue
        case .startProtocol(let name): intent = "startProtocol"; values["name"] = name
        case .timeLeft(let name): intent = "timeLeft"; values["name"] = name
        case .stopTimer(let name): intent = "stopTimer"; values["name"] = name
        case .pauseTimer(let name): intent = "pauseTimer"; values["name"] = name
        case .resumeTimer(let name): intent = "resumeTimer"; values["name"] = name
        case .repeatCalculation(let volume):
            intent = "repeatCalculation"
            values["volume"] = "\(number(volume.value(in: .milliliters))) mL"
        case .remind(let reminder):
            intent = "remind"
            values["text"] = reminder.text
            values["when"] = reminder.when.map(describe)
        case .thing(let request): intent = "thing"; values["name"] = request.name
        case .unrecognized: intent = "unrecognized"
        }
    }

    private func describe(_ when: Reminder.When) -> String {
        switch when {
        case .after(let span): return "after \(seconds(span))"
        case .every(let span, let times): return "every \(seconds(span))" + (times.map { " x\($0)" } ?? "")
        case .at(let time, let day):
            let minute = time.minute < 10 ? "0\(time.minute)" : "\(time.minute)"
            return "at \(time.hour):\(minute)" + (time.period.map { " \($0.rawValue)" } ?? "")
                + (day == .tomorrow ? " tomorrow" : "")
        }
    }

    private func seconds(_ span: TimeSpan) -> String { "\(number(span.value(in: .seconds))) s" }
    private func number(_ value: Double) -> String {
        let rounded = (value * 1e6).rounded() / 1e6
        return rounded == rounded.rounded() ? "\(Int(rounded))" : "\(rounded)"
    }

    func describe(_ key: String) -> String {
        known.first { $0.field.rawValue == key }.map { "\($0.value)" } ?? "absent"
    }

    func matches(_ key: String, _ wanted: String) -> Bool {
        if let text = values[key] { return text == wanted }
        guard let value = known.first(where: { $0.field.rawValue == key })?.value else { return false }
        let parts = wanted.split(separator: " ", maxSplits: 1).map(String.init)
        guard let amount = Double(parts[0]) else { return false }
        if case .count(let count) = value { return parts.count == 1 && Double(count) == amount }
        guard parts.count == 2, let quantity = value.quantity else { return false }
        return quantityMatches(quantity, amount, parts[1])
    }

    private func quantityMatches<Q: Quantity>(_ quantity: Q, _ amount: Double, _ symbol: String) -> Bool {
        guard let unit = Q.Unit(rawValue: symbol) else { return false }
        return close(quantity, Q(amount, unit))
    }
}
