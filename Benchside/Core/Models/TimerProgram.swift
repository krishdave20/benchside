/// A timer with several steps, such as a PCR program. Stages run in order.
struct TimerProgram: Hashable, Codable, Sendable {
    struct Step: Hashable, Codable, Sendable {
        /// What happens in the step, such as "denature". Nil if it was not said.
        var name: String?
        var temperature: Temperature?
        /// Nil means hold until someone stops it.
        var duration: TimeSpan?
    }

    /// Steps that run together, `repeats` times.
    struct Stage: Hashable, Codable, Sendable {
        var steps: [Step]
        var repeats: Int
    }

    var stages: [Stage]
}
