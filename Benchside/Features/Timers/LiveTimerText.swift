import Foundation

/// Words for the Lock Screen and the Dynamic Island. They are all made here, so the extension only draws.
struct LiveTimerText {
    static let mostRows = 3
    /// More than fit, so that some are left when the first have passed.
    private static let mostSteps = 8
    private static let fewerSteps = 3
    private let text = TimerText()

    /// Nil if there is nothing to show.
    func state(for runs: [TimerRun], at date: Date) -> TimerActivityState? {
        let timers = LiveTimer.all(runs, at: date)
        guard !timers.isEmpty else { return nil }
        let rows = timers.prefix(Self.mostRows)
        let left = timers.count - rows.count
        return TimerActivityState(
            rows: rows.map { row($0, steps: rows.count == 1 ? Self.mostSteps : Self.fewerSteps) },
            more: left == 0 ? nil : Copy.text("live.more.\(left == 1 ? "one" : "other")", String(left)),
            openApp: Copy.text("live.open"))
    }

    private func row(_ timer: LiveTimer, steps: Int) -> TimerActivityState.Row {
        var row = TimerActivityState.Row(id: timer.id, name: short(text.name(timer.name)), line: line(timer))
        if let until = timer.until { (row.from, row.until) = (until.addingTimeInterval(-LiveTimer.systemLimit), until) }
        row.symbol = switch timer.status {
        case .counting: nil
        case .waiting: "hand.raised.fill"
        case .paused: "pause.fill"
        }
        row.coming = timer.coming.prefix(steps).map {
            .init(at: $0.at, words: Copy.text("live.moment", clock($0.at), short(text.name($0.name))))
        }
        return row
    }

    private func line(_ timer: LiveTimer) -> String {
        let status = switch timer.status {
        case .counting(let until, let waitsThen):
            Copy.text("live.\(waitsThen ? "waits" : "ends")\(timer.isEstimate ? ".about" : "")", clock(until))
        case .waiting(let step): step.map { Copy.text("live.waiting.step", short(text.name($0))) } ?? Copy.text("live.waiting")
        case .paused(let left): left.map { Copy.text("live.paused", length($0)) } ?? Copy.text("live.paused.waiting")
        }
        guard !timer.cycles.isEmpty else { return status }
        return Copy.text("live.cycles", status, timer.cycles.map(String.init).joined(separator: " + "))
    }

    private func clock(_ date: Date) -> String { date.formatted(date: .omitted, time: .shortened) }

    private func length(_ seconds: TimeInterval) -> String {
        let time = Duration.seconds(seconds.rounded(.up))
        return seconds < 3600 ? time.formatted(.time(pattern: .minuteSecond)) : time.formatted(.time(pattern: .hourMinuteSecond))
    }

    /// iOS takes 4 KB in all, counted in bytes, and a line has no room for more than this anyway.
    private func short(_ words: String) -> String {
        guard words.utf8.count > 60 else { return words }
        var cut = words
        while cut.utf8.count > 57 { cut.removeLast() }
        return cut.trimmed + "..."
    }
}
