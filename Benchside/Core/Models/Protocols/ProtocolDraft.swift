import Foundation

/// What the app made of one kind of number in a line of text.
enum Reading<Value: Hashable & Sendable>: Hashable, Sendable {
    case none
    case read(Value)
    /// There is something here that could be read more than one way. The person picks, from
    /// what it might mean or by leaving it out.
    case unclear([Value])

    var value: Value? {
        if case .read(let value) = self { value } else { nil }
    }

    var isUnclear: Bool {
        if case .unclear = self { true } else { false }
    }
}

/// One line of pasted text, before it is a step. The name keeps the whole line as written, so
/// a number that was not read is still there to see.
struct DraftStep: Identifiable, Hashable, Sendable {
    let id: UUID
    var name: String
    var notes = ""
    var time = Reading<TimeSpan>.none
    var temperature = Reading<Temperature>.none
    var speed = Reading<SpinSpeed>.none

    /// `follows` is the list marker that came before the text, if there was one.
    init(_ text: String, follows marker: Character? = nil) {
        id = UUID()
        name = text
        time = StepReader.time(in: text)
        temperature = StepReader.temperature(in: text, follows: marker)
        speed = StepReader.speed(in: text)
    }

    var isUnclear: Bool { time.isUnclear || temperature.isUnclear || speed.isUnclear }

    var step: ProtocolStep {
        ProtocolStep(
            id: id, name: name.trimmed, notes: notes, timer: time.value.map { .single($0) },
            temperature: temperature.value, speed: speed.value)
    }
}

/// Steps typed or pasted as text, one on each line. Plain text and Markdown both work.
struct ProtocolDraft: Hashable, Sendable {
    /// The first heading, if it comes before the steps.
    var name: String?
    var steps: [DraftStep] = []

    init(_ text: String) {
        var section: String?
        // The indent of the last list item, for lines that belong under it.
        var itemIndent: Int?
        for line in text.components(separatedBy: .newlines) {
            let text = Self.plain(line)
            guard !text.isEmpty, !Self.isDecoration(text) else { continue }
            if let heading = text.wholeMatch(of: /#{1,6}\s+(.+?)[\s#]*/) {
                if name == nil, steps.isEmpty, section == nil {
                    name = String(heading.1)
                } else {
                    // A second heading in a row must not push out the first.
                    section = [section, String(heading.1)].compactMap { $0 }.joined(separator: "\n")
                }
                itemIndent = nil
                continue
            }
            let indent = line.prefix(while: \.isWhitespace).reduce(0) { $0 + ($1 == "\t" ? 4 : 1) }
            let item = Self.withoutMarker(text)
            guard !item.text.isEmpty else { continue }
            if let itemIndent, indent >= itemIndent + 2, let last = steps.indices.last {
                steps[last].notes = Self.joined(steps[last].notes, item.text)
                continue
            }
            var step = DraftStep(item.text, follows: item.marker)
            step.notes = section ?? ""
            section = nil
            steps.append(step)
            itemIndent = item.marker == nil ? nil : indent
        }
        // A heading with nothing under it. Shown as a step, so that no line goes missing.
        if let section { steps += section.components(separatedBy: "\n").map { DraftStep($0) } }
    }

    var unclearSteps: Int { steps.filter(\.isUnclear).count }

    func content(named name: String) -> ProtocolContent {
        ProtocolContent(name: name.trimmed, steps: steps.map(\.step))
    }

    // MARK: Lines

    private static func joined(_ a: String, _ b: String) -> String { a.isEmpty ? b : a + "\n" + b }

    /// Without the marks Markdown uses for bold and code. Single stars and underscores stay,
    /// since they also turn up in names.
    private static func plain(_ line: String) -> String {
        line.replacingOccurrences(of: "**", with: "").replacingOccurrences(of: "__", with: "")
            .replacingOccurrences(of: "`", with: "").trimmed
    }

    /// A ruled line, or the row of dashes under a table's heading.
    private static func isDecoration(_ text: String) -> Bool {
        text.allSatisfy { "-*_=|: ".contains($0) }
    }

    /// Takes off "1.", "2)", "Step 3:", a bullet or a check box. "1.5 mL" and "1: 10"
    /// are not markers.
    private static func withoutMarker(_ text: String) -> (text: String, marker: Character?) {
        if let match = text.firstMatch(of: /^(?:[Ss]tep\s+\d{1,3}[.):]|\d{1,3}[.)])\s+/) {
            return (String(text[match.range.upperBound...]).trimmed, "1")
        }
        if let match = text.firstMatch(of: /^([-*+•◦▪‣·])\s+(?:\[[ xX]?\]\s+)?/) {
            return (String(text[match.range.upperBound...]).trimmed, match.1.first)
        }
        return (text, nil)
    }
}
