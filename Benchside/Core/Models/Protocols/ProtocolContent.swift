import Foundation

/// What a protocol says. `BenchProtocol` adds the identity and the version.
struct ProtocolContent: Hashable, Codable, Sendable {
    /// Positions count from 1, as a person would.
    enum Problem: Error, Hashable {
        case noName
        case stepWithoutName(step: Int)
        case badTimer(step: Int, TimerRun.Problem)
        /// Two steps with the same ID.
        case repeatedStep(step: Int)
        case materialWithoutName(material: Int)
        case badAmount(material: Int)
        case badConcentration(material: Int)
    }

    var name: String
    var notes = ""
    var materials: [Material] = []
    var steps: [ProtocolStep] = []

    /// A draft with no steps is fine to save. It cannot be run.
    func check() throws {
        guard !name.isBlank else { throw Problem.noName }
        for (index, material) in materials.enumerated() {
            guard !material.name.isBlank else { throw Problem.materialWithoutName(material: index + 1) }
            if let amount = material.amount, !Material.isAmount(amount) {
                throw Problem.badAmount(material: index + 1)
            }
            if let concentration = material.concentration, !Material.isConcentration(concentration) {
                throw Problem.badConcentration(material: index + 1)
            }
        }
        var seen: Set<UUID> = []
        for (index, step) in steps.enumerated() {
            guard seen.insert(step.id).inserted else { throw Problem.repeatedStep(step: index + 1) }
            switch step.problem {
            case .noName: throw Problem.stepWithoutName(step: index + 1)
            case .badTimer(let reason): throw Problem.badTimer(step: index + 1, reason)
            case nil: break
            }
        }
    }
}

struct ProtocolStep: Identifiable, Hashable, Codable, Sendable {
    enum Problem: Hashable, Sendable {
        case noName
        case badTimer(TimerRun.Problem)
    }

    /// Stays the same when the step is edited, so a run can tell which step an edit belongs to.
    let id: UUID
    var name: String
    var notes: String
    var timer: TimerProgram?

    init(id: UUID = UUID(), name: String, notes: String = "", timer: TimerProgram? = nil) {
        self.id = id
        self.name = name
        self.notes = notes
        self.timer = timer
    }

    var problem: Problem? {
        if name.isBlank { return .noName }
        guard let timer else { return nil }
        // Starting a run is what checks a program, so a step can never hold a timer that
        // would refuse to start.
        do {
            _ = try TimerRun(program: timer, start: .distantPast)
            return nil
        } catch {
            return .badTimer(error as? TimerRun.Problem ?? .noSteps)
        }
    }
}

struct Material: Identifiable, Hashable, Codable, Sendable {
    let id: UUID
    var name: String
    /// How much to take: a mass, a volume, moles or enzyme units.
    var amount: RecordedValue?
    var concentration: RecordedValue?
    var notes: String

    init(
        id: UUID = UUID(), name: String, amount: RecordedValue? = nil,
        concentration: RecordedValue? = nil, notes: String = ""
    ) {
        self.id = id
        self.name = name
        self.amount = amount
        self.concentration = concentration
        self.notes = notes
    }

    static func isAmount(_ value: RecordedValue) -> Bool {
        switch value {
        case .mass, .volume, .amount, .enzymeActivity: isPositive(value)
        default: false
        }
    }

    static func isConcentration(_ value: RecordedValue) -> Bool {
        // `Concentration` is the protocol that marks every type C1V1 applies to.
        value.quantity is any Concentration && isPositive(value)
    }

    private static func isPositive(_ value: RecordedValue) -> Bool {
        guard let number = value.quantity?.baseValue else { return false }
        return number > 0 && number.isFinite
    }
}

extension TimerProgram {
    /// One step with a set time.
    static func single(_ duration: TimeSpan) -> TimerProgram {
        TimerProgram(stages: [Stage(steps: [Step(duration: duration)], repeats: 1)])
    }
}

extension String {
    var trimmed: String { trimmingCharacters(in: .whitespacesAndNewlines) }
    var isBlank: Bool { trimmed.isEmpty }
}
