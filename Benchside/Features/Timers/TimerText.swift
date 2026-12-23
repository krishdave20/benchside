import Foundation

/// Words for alerts and for what can go wrong with timers.
struct TimerText {
    private static let finishedLines = 6
    var quantities = QuantityText()

    func name(_ name: String?) -> String {
        guard let name, let first = name.first else { return Copy.text("timer.unnamed") }
        return first.uppercased() + name.dropFirst()
    }

    func request(for alert: TimerAlert, run: TimerRun) -> AlertRequest {
        let (title, body) = words(for: alert, run: run)
        let time = Int((alert.date.timeIntervalSinceReferenceDate * 1000).rounded())
        return AlertRequest(
            id: "\(AlertRequest.prefix)\(run.id.uuidString).\(time)", timer: run.id, date: alert.date,
            title: title, body: body)
    }

    private func words(for alert: TimerAlert, run: TimerRun) -> (title: String, body: String) {
        let name = name(run.name)
        switch alert.kind {
        case .finished:
            guard let last = run.program.stages.last?.steps.last, last.duration == nil else {
                // Picked by the time, so planning again does not change it.
                let line = Int(alert.date.timeIntervalSinceReferenceDate) % Self.finishedLines + 1
                return (Copy.text("alert.finished", name), Copy.text("alert.finished.line.\(line)"))
            }
            let body = last.temperature.map { Copy.text("alert.finished.hold.temperature", screen(.temperature($0))) }
            let step = last.name.map { Copy.text("alert.step.name", self.name($0)) + " " } ?? ""
            return (Copy.text("alert.finished.hold", name), step + (body ?? Copy.text("alert.finished.hold.body")))
        case .hold(let place):
            let step = place.step.name.map { Copy.text("alert.step.name", self.name($0)) + " " } ?? ""
            return (Copy.text("alert.hold", name), step + Copy.text("alert.hold.body"))
        case .cycle(let place):
            return (Copy.text("alert.cycle", name, String(place.cycle), String(place.cycles)), detail(place.step))
        case .step(let place):
            let step = place.step.name.map { self.name($0) } ?? Copy.text("alert.step.unnamed")
            return (Copy.text("alert.step", name, step), time(place.step))
        }
    }

    private func detail(_ step: TimerProgram.Step) -> String {
        guard let name = step.name, let duration = step.duration else { return time(step) }
        return Copy.text("alert.step.body", self.name(name), screen(.time(duration)))
    }

    private func time(_ step: TimerProgram.Step) -> String {
        step.duration.map { Copy.text("alert.step.time", screen(.time($0))) } ?? ""
    }

    private func screen(_ value: RecordedValue) -> String { quantities.screen(value, field: .elapsedTime) }

    // MARK: In the app

    func notice(_ notice: TimerBoard.Notice) -> String {
        switch notice {
        case .notificationsOff: Copy.text("alerts.off")
        case .timersWithoutAlert(let count): counted("alerts.noRoom", count)
        case .alertsFailed(let count): counted("alerts.failed", count)
        case .alertsLeftOut(let count): counted("alerts.leftOut", count)
        }
    }

    func notice(_ notice: TimerBoard.StorageNotice) -> String {
        switch notice {
        case .notSaved: Copy.text("timers.notSaved")
        case .unreadable(let count): counted("timers.unreadable", count)
        }
    }

    func clash(_ first: String?, _ second: String?) -> String {
        Copy.text("timers.clash", name(first), name(second))
    }

    private func counted(_ key: String, _ count: Int) -> String {
        Copy.text("\(key).\(count == 1 ? "one" : "other")", String(count))
    }
}
