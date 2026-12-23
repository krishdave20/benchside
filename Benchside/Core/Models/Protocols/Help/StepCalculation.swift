import Foundation

/// A calculation that the words of a step call for, with the numbers the step states outright.
struct StepCalculation: Hashable, Sendable {
    enum Tool: String, CaseIterable, Sendable {
        case dilution, antibiotic, molarity, percentWeight, percentVolume, serialDilution, masterMix, gel
        case dnaConcentration, protein, digest, ligation, transformation, primer
        case targetOpticalDensity, growth, colonies, cellCount, split, seeding
        /// Speed from a force, and force from a speed.
        case speed, force
    }

    let tool: Tool
    /// Everything else stays empty, for the person to fill in.
    var known: [Field: RecordedValue] = [:]

    /// The same calculation, found in two sentences. A number they disagree about is left out.
    func merged(with other: StepCalculation) -> StepCalculation {
        var merged = self
        for (field, value) in other.known {
            if let mine = known[field], mine != value { merged.known[field] = nil } else { merged.known[field] = value }
        }
        return merged
    }
}

/// Finds the calculations in a step. Fixed rules, and nothing rather than a doubtful match.
enum StepCalculations {
    /// More than this is a menu and not a suggestion.
    static let most = 2

    static func find(in step: ProtocolStep) -> [StepCalculation] {
        var found = step.sentences.flatMap { StepCalculationRules(sentence: $0).matches }
        // A saved force is one the person checked, so it stands even where the text has several.
        if case .force(let force)? = step.speed {
            let saved = StepCalculation(tool: .speed, known: [.force: force.recorded])
            if let index = found.firstIndex(where: { $0.tool == .speed }) { found[index] = saved } else { found.append(saved) }
            found = found.enumerated().filter { $0.element.tool != .speed || $0.element == saved }.map(\.element)
        }
        let merged = found.reduce(into: [StepCalculation]()) { all, next in
            if let index = all.firstIndex(where: { $0.tool == next.tool }) {
                all[index] = all[index].merged(with: next)
            } else {
                all.append(next)
            }
        }
        return Array(merged.prefix(most))
    }
}
