import SwiftUI

/// A session as one page for a lab notebook. Everything on it was saved with the session.
struct SessionPaper {
    private let text = SessionText()
    private let calculations = CalculationText()

    /// Brain dumps are private, so they are left out here as in a methods draft.
    static func entries(_ session: Session) -> [LogEntry] {
        session.entries.filter { $0.note?.tags.contains(.dump) != true }
    }

    static func leftOut(_ session: Session) -> Int { session.entries.count - entries(session).count }

    func paper(_ session: Session, topic: String? = nil) -> Paper {
        let day = session.startedAt.formatted(date: .long, time: .omitted)
        let start = session.startedAt.formatted(date: .omitted, time: .shortened)
        let end = session.endedAt.map { time($0, in: session) } ?? Copy.text("paper.running")
        var about = [Copy.text("paper.span", day, start, end)]
        if let topic { about.append(Copy.text("paper.topic", topic)) }
        let entries = Self.entries(session)
        var parts = entries.map { part($0, in: session) }
        if entries.isEmpty { parts.append(.init(lines: [Copy.text("session.nothing")])) }
        if !session.bottlesUsed.isEmpty {
            parts.append(.init(heading: Copy.text("session.bottles"), lines: bottles(session), isList: true))
        }
        return Paper(title: session.title ?? Copy.text("paper.title"), subtitle: about.joined(separator: "\n"), parts: parts)
    }

    /// One that was picked for a run brings its label along, once for each material.
    private func bottles(_ session: Session) -> [String] {
        let picked = session.runBottles
        return picked.map { UsedBottleText().line($0) }
            + session.bottlesUsed.filter { bottle in !picked.contains { $0.bottle == bottle.id } }.map(\.name)
    }

    /// With the day in front if it was not the day the session began.
    private func time(_ date: Date, in session: Session) -> String { text.moment(date, now: session.startedAt) }

    private func part(_ entry: LogEntry, in session: Session) -> Paper.Part {
        let at = time(entry.at, in: session)
        let when = entry.earlier.isEmpty ? at : Copy.text("entry.changed", at)
        let (title, lines) = words(entry.content)
        return .init(heading: "\(when)  \(title)", lines: lines)
    }

    private func words(_ content: LogEntry.Content) -> (String, [String]) {
        switch content {
        case .note(let note):
            // A heading of its own, so the words below it are exactly what was written.
            return ([Copy.text("paper.note"), text.detail(content)].compactMap(\.self).joined(separator: ", "), [note.text])
        case .calculation(let made):
            let record = made.record
            var lines = record.inputs.map { line($0, of: made) }
            // A plate has none, only what is in its wells.
            if let formula = record.formula.nilIfBlank { lines.append(Copy.text("paper.formula", formula)) }
            lines += record.results.map { Copy.text("paper.result", line($0, of: made)) }
            lines += record.warnings.map { calculations.warning($0) }
            if let bottle = made.bottle { lines.append(Copy.text("entry.bottle", bottle.name)) }
            return (text.title(content), lines)
        case .timer(let event):
            guard case .started(let program) = event.kind else { break }
            return (text.title(content), [Copy.text("entry.timer.started.time", MethodsWriter().words(program))])
        case .step(let event):
            let step = event.step.step
            let settings = [step.temperature.map(RecordedValue.temperature), step.speed?.quantity.recorded]
                .compactMap(\.self).map(value) + [step.timer.map(MethodsWriter().words)].compactMap(\.self)
            return (text.title(content), [text.detail(content), settings.joined(separator: ", ").nilIfBlank, step.notes.nilIfBlank]
                .compactMap(\.self))
        case .reading(let reading):
            return (text.title(content), [value(reading.value) + estimate(reading.isEstimate)])
        }
        return (text.title(content), [text.detail(content)].compactMap(\.self))
    }

    /// Results are not rounded to the four digits the screen shows.
    private func line(_ item: RecordedItem, of made: LoggedCalculation) -> String {
        let value = calculations.quantities.screen(item.value, field: item.field, precision: .input)
        let source = item.source.map { ". \(Copy.text("record.source", $0))" } ?? ""
        return "\(calculations.label(item, reagent: made.reagent)): \(value)\(estimate(item.isEstimate))\(source)"
    }

    private func value(_ value: RecordedValue) -> String { calculations.quantities.screen(value, field: .volume) }
    private func estimate(_ isEstimate: Bool) -> String { isEstimate ? " (\(Copy.text("week.methods.estimate")))" : "" }
}

/// The page as it will be sent, to read before it goes anywhere.
struct SessionPaperView: View {
    let id: Session.ID
    @Environment(SessionLog.self) private var log
    @Environment(TopicBook.self) private var topics
    @Environment(\.dismiss) private var dismiss

    var body: some View {
        NavigationStack {
            ScrollView {
                if let session = log[id] {
                    let paper = paper(session)
                    VStack(alignment: .leading, spacing: 14) {
                        let leftOut = SessionPaper.leftOut(session)
                        if leftOut > 0 { Text(SessionText().count("paper.leftOut", leftOut)).font(.callout).foregroundStyle(Look.faintInk) }
                        PaperPreview(paper: paper).sketchCard()
                    }
                    .padding(16)
                }
            }
            .background { PageBackground() }
            .foregroundStyle(Look.ink)
            .navigationTitle(Copy.text("paper.title"))
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) { Button(Copy.text("note.close")) { dismiss() } }
                ToolbarItem(placement: .primaryAction) { if let session = log[id] { SharePaperMenu(paper: paper(session), table: SessionTable().table(session)) } }
            }
        }
        .tint(Look.accent)
    }

    private func paper(_ session: Session) -> Paper { SessionPaper().paper(session, topic: topics.list.label(session.topic)) }
}

struct PaperPreview: View {
    let paper: Paper

    var body: some View {
        VStack(alignment: .leading, spacing: 14) {
            VStack(alignment: .leading, spacing: 4) {
                Text(paper.title).font(Look.title(.title2)).accessibilityAddTraits(.isHeader)
                if !paper.subtitle.isEmpty { Text(paper.subtitle).font(.subheadline).foregroundStyle(Look.faintInk) }
            }
            ForEach(Array(paper.parts.enumerated()), id: \.offset) { _, part in
                VStack(alignment: .leading, spacing: 4) {
                    if let heading = part.heading { Text(heading).font(.headline).accessibilityAddTraits(.isHeader) }
                    ForEach(Array(part.lines.enumerated()), id: \.offset) { _, line in Text(line) }
                }
            }
        }
        .monospacedDigit()
        .textSelection(.enabled)
        .frame(maxWidth: .infinity, alignment: .leading)
    }
}
