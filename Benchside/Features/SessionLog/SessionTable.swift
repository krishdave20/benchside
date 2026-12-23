import Foundation

/// The numbers of a session as rows, one for each value. The same entries as on `SessionPaper`.
struct SessionTable {
    private let text = SessionText()
    private let calculations = CalculationText()
    private static let columns = ["date", "time", "entry", "value", "number", "unit", "notes"]

    func table(_ session: Session) -> PaperTable {
        let rows = SessionPaper.entries(session).flatMap { entry in
            let when = Self.when(entry.at)
            return cells(entry.content).map { when + $0 }
        }
        return PaperTable(
            title: session.title ?? Copy.text("paper.title"), rows: [Self.columns.map { Copy.text("table.\($0)") }] + rows)
    }

    /// "2026-12-23" and "21:40", by the clock on the wall.
    static func when(_ date: Date, in zone: TimeZone = .current) -> [String] {
        var calendar = Calendar(identifier: .gregorian)
        calendar.timeZone = zone
        let parts = calendar.dateComponents([.year, .month, .day, .hour, .minute], from: date)
        func two(_ number: Int?) -> String { String(format: "%02d", number ?? 0) }
        return ["\(parts.year ?? 0)-\(two(parts.month))-\(two(parts.day))", "\(two(parts.hour)):\(two(parts.minute))"]
    }

    /// What it is, the value's name, the number, its unit, and any words.
    private func cells(_ content: LogEntry.Content) -> [[String]] {
        let title = text.title(content)
        switch content {
        case .note(let note): return [[Copy.text("paper.note"), "", "", "", note.text]]
        case .calculation(let made):
            return made.record.inputs.map { row(title, $0, made, isResult: false) }
                + made.record.results.map { row(title, $0, made, isResult: true) }
        case .reading(let reading):
            return [[title, ""] + pair(reading.value, .volume) + [estimate(reading.isEstimate)]]
        case .timer(let event):
            guard case .started(let program) = event.kind else { break }
            return [[title, "", "", "", MethodsWriter().words(program)]]
        case .step(let event):
            let step = event.step.step
            let settings: [(String, RecordedValue)] = [
                step.temperature.map { ("table.temperature", .temperature($0)) }, step.speed.map { ("table.speed", $0.quantity.recorded) },
            ].compactMap(\.self)
            return [[title, "", "", "", text.detail(content) ?? ""]]
                + settings.map { [title, Copy.text($0.0)] + pair($0.1, .volume) + [""] }
        }
        return [[title, "", "", "", text.detail(content) ?? ""]]
    }

    private func row(_ title: String, _ item: RecordedItem, _ made: LoggedCalculation, isResult: Bool) -> [String] {
        let label = calculations.label(item, reagent: made.reagent)
        let notes = [estimate(item.isEstimate), item.source ?? ""].filter { !$0.isEmpty }.joined(separator: ", ")
        return [title, isResult ? Copy.text("paper.result", label) : label] + pair(item.value, item.field) + [notes]
    }

    private func pair(_ value: RecordedValue, _ field: Field) -> [String] {
        calculations.quantities.cells(value, field: field).map { [$0.number, $0.unit] }
            ?? [calculations.quantities.screen(value, field: field), ""]
    }

    private func estimate(_ isEstimate: Bool) -> String { isEstimate ? Copy.text("week.methods.estimate") : "" }
}
