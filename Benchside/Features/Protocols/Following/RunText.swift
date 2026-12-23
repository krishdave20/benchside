import Foundation

/// Words for following a protocol.
struct RunText {
    private static let doneLines = 3
    private let text = ProtocolText()

    func place(_ run: ProtocolRun) -> String {
        guard let step = run.current else { return Copy.text("protocol.run.end") }
        let place = Copy.text("protocol.run.place", String(run.number(of: step)), String(run.stepCount))
        return step.isRepeat ? Copy.text("protocol.run.again", place) : place
    }

    /// Nil for a step still to do.
    func outcome(_ outcome: RunStep.Outcome) -> String? {
        switch outcome {
        case .pending: nil
        case .done(let date): Copy.text("protocol.run.done", time(date))
        case .skipped(let reason, let date): join("protocol.run.skipped", date, reason)
        case .stopped(let reason, let date): join("protocol.run.stopped", date, reason)
        }
    }

    func symbol(_ outcome: RunStep.Outcome) -> String {
        switch outcome {
        case .pending: "circle"
        case .done: "checkmark.circle.fill"
        case .skipped: "forward.fill"
        case .stopped: "stop.circle.fill"
        }
    }

    func tally(_ tally: ProtocolRun.Tally) -> [String] {
        var lines = [Copy.text("protocol.run.tally.done", String(tally.done), text.counted("protocol.steps", tally.total))]
        if tally.skipped > 0 { lines.append(text.counted("protocol.run.tally.skipped", tally.skipped)) }
        if tally.notReached > 0 { lines.append(text.counted("protocol.run.tally.left", tally.notReached)) }
        return lines
    }

    /// Only for a run where everything went to plan. Picked by the start time, so it stays put.
    func doneLine(_ run: ProtocolRun) -> String? {
        guard run.tally.done == run.tally.total, !run.hasNotes, !run.steps.contains(where: \.isRepeat) else { return nil }
        let line = abs(Int(run.startedAt.timeIntervalSinceReferenceDate)) % Self.doneLines + 1
        return Copy.text("protocol.run.finished.line.\(line)")
    }

    private func join(_ key: String, _ date: Date, _ reason: String?) -> String {
        Copy.text(key, time(date)) + (reason.map { " " + $0 } ?? "")
    }

    private func time(_ date: Date) -> String { date.formatted(date: .omitted, time: .shortened) }
}
