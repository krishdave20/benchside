import Foundation

/// A cycler program written out in full, such as "6 cycles of 37 °C for 5 min and 21 °C for 5 min".
///
/// Every part has to be read, with one temperature and one time each. A range, a ramp or a hold in it
/// means the words stay words, because half a program would be worse than none.
enum StepCycles {
    static func read(_ sentences: [String]) -> FoundTime? {
        let timed = sentences.filter(StepWaits.mentionsTime)
        guard timed.count == 1, let text = timed.first else { return nil }
        let body = text.replacing(/^(?:run|cycle|program)\b:?\s*(?:at\s+)?/.ignoresCase(), with: "").replacing(/\.$/, with: "")
        var stages: [TimerProgram.Stage] = []
        // Only "then" or a semicolon says where the cycles end.
        for block in body.split(separator: /\s*;\s*(?:then\s+)?|,?\s+then\s+/.ignoresCase()) {
            guard let stage = stage(block) else { return nil }
            stages.append(stage)
        }
        guard stages.contains(where: { $0.repeats > 1 }) else { return nil }
        let program = TimerProgram(stages: stages)
        guard (try? TimerRun(program: program, start: .distantPast)) != nil else { return nil }
        return FoundTime(words: text, choices: [program])
    }

    private static func stage(_ text: Substring) -> TimerProgram.Stage? {
        var rest = text
        var repeats = 1
        if let count = text.prefixMatch(of: /(\d{1,3})\s*(?:x|×)?\s*cycles?\s*(?:of|:)\s*/.ignoresCase()) {
            guard let number = Int(count.1), number > 0 else { return nil }
            repeats = number
            rest = text[count.range.upperBound...]
        }
        var steps: [TimerProgram.Step] = []
        for part in rest.split(separator: /,\s*(?:and\s+)?|\s+and\s+/.ignoresCase()) {
            guard let match = part.wholeMatch(of: /(\d+(?:\.\d+)?)\s*°\s*C\s+(?:for\s+)?(\d+(?:\.\d+)?)\s*([A-Za-z]+)/),
                let degrees = Double(match.1), let time = Double(match.2), let unit = StepReader.timeUnit(match.3)
            else { return nil }
            steps.append(TimerProgram.Step(temperature: Temperature(degrees, .celsius), duration: TimeSpan(time, unit)))
        }
        // The same temperature twice could be the start of what comes after the cycles.
        let temperatures = steps.compactMap(\.temperature)
        guard !steps.isEmpty, repeats == 1 || (steps.count <= 3 && Set(temperatures).count == temperatures.count) else { return nil }
        return TimerProgram.Stage(steps: steps, repeats: repeats)
    }
}
