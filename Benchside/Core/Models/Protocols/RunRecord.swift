import Foundation

/// One attempt at one step in a run.
struct RunStep: Identifiable, Hashable, Codable, Sendable {
    enum Outcome: Hashable, Codable, Sendable {
        case pending
        case done(at: Date)
        case skipped(reason: String?, at: Date)
        /// Given up part way, to start the step again.
        case stopped(reason: String?, at: Date)
    }

    /// Belongs to this attempt. `step.id` is shared by every attempt at the same step.
    let id: UUID
    /// The step as it is to be done, or was done, in this run.
    var step: ProtocolStep
    /// The step as the protocol had it when the run began. Nil if it was added during the run.
    let planned: ProtocolStep?
    var outcome = Outcome.pending
    /// True if this is a second or later attempt.
    var isRepeat = false

    /// Done, skipped or stopped. A settled step is never edited.
    var isSettled: Bool { outcome != .pending }
}

/// Something that happened to a run, other than doing or skipping a step. Steps are named by
/// `RunStep.id`.
struct RunChange: Hashable, Codable, Sendable {
    enum Kind: Hashable, Codable, Sendable {
        case changed(step: UUID, from: ProtocolStep, to: ProtocolStep, reason: String?)
        case added(step: UUID)
        /// Positions in the run, counted from 0.
        case moved(step: UUID, from: Int, to: Int)
        case repeated(step: UUID, as: UUID, reason: String?)
        /// A step marked by mistake, and what it had been marked.
        case reopened(step: UUID, was: RunStep.Outcome)
        /// The step is nil if the note came after the last one.
        case noted(step: UUID?, String)
    }

    let kind: Kind
    let at: Date
}
