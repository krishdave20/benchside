import SwiftUI

/// Two runs of one protocol, with only what differs.
struct CompareView: View {
    let id: FollowedRun.ID
    @State private var picked: FollowedRun.ID?
    @Environment(ProtocolDesk.self) private var desk
    @Environment(SessionLog.self) private var log

    var body: some View {
        List {
            if let run = desk[id], let other = other(than: run) {
                VStack(alignment: .leading, spacing: 2) {
                    Text(CompareText.moment(run)).font(.headline)
                    QuietMenu("compare.with", value: Binding { other.id } set: { picked = $0 }, choices: desk.comparable(to: run).map(\.id), canBreak: true) { id in
                        desk[id].map(CompareText.moment) ?? ""
                    }
                    Text(Copy.text("compare.about")).font(.callout).foregroundStyle(Look.faintInk)
                }
                .onPage(.first)
                if let comparison = RunComparison(run.run, other.run, sessions: log.all) {
                    differences(comparison)
                    shared(comparison)
                }
            }
        }
        .inkList()
        .navigationTitle(Copy.text("compare.title"))
        .navigationBarTitleDisplayMode(.inline)
    }

    /// The one before this, unless another was picked.
    private func other(than run: FollowedRun) -> FollowedRun? {
        let others = desk.comparable(to: run)
        return others.first { $0.id == picked } ?? others.first { $0.run.startedAt < run.run.startedAt } ?? others.last
    }

    @ViewBuilder private func differences(_ comparison: RunComparison) -> some View {
        let text = CompareText()
        let values = comparison.values.flatMap(text.rows)
        let notes = !(comparison.earlierNotes.isEmpty && comparison.laterNotes.isEmpty)
        if comparison.steps.isEmpty, comparison.outcomes.isEmpty, !notes, values.isEmpty {
            Text(Copy.text("compare.none")).font(.headline).onPage()
        }
        if !comparison.steps.isEmpty {
            SheetTitle("compare.protocol")
            ForEach(Array(comparison.steps.enumerated()), id: \.offset) { index, difference in
                DifferenceRow(difference: difference).onSheet(row: index, of: comparison.steps.count, hasIcon: false)
            }
        }
        if !comparison.outcomes.isEmpty {
            SheetTitle("compare.outcomes")
            ForEach(Array(comparison.outcomes.enumerated()), id: \.offset) { index, step in
                ThenNow(row: .init(title: step.name, then: text.fate(step.earlier), now: text.fate(step.later)))
                    .onSheet(row: index, of: comparison.outcomes.count, hasIcon: false)
            }
        }
        if !values.isEmpty {
            SheetTitle("compare.values")
            ForEach(Array(values.enumerated()), id: \.offset) { index, row in
                ThenNow(row: row).onSheet(row: index, of: values.count, hasIcon: false)
            }
        }
        if notes {
            SheetTitle("compare.notes")
            ThenNow(row: .init(title: nil, then: text.list(comparison.earlierNotes), now: text.list(comparison.laterNotes))).onSheet()
        }
    }

    @ViewBuilder private func shared(_ comparison: RunComparison) -> some View {
        SheetTitle("compare.shared")
        if comparison.sharesSession {
            Text(Copy.text("compare.sameSession")).foregroundStyle(Look.faintInk).onPage()
        } else if comparison.sharedBottles.isEmpty {
            Text(Copy.text("compare.shared.none")).foregroundStyle(Look.faintInk).onPage()
        }
        ForEach(Array(comparison.sharedBottles.enumerated()), id: \.element.id) { index, bottle in
            Label(bottle.name, systemImage: "waterbottle").font(.headline).frame(minHeight: 44)
                .onSheet(row: index, of: comparison.sharedBottles.count)
        }
    }
}

/// In a session: a way to compare each protocol that was also run some other time.
struct CompareRows: View {
    let runs: [FollowedRun]

    var body: some View {
        ForEach(Array(runs.enumerated()), id: \.element.id) { index, run in
            NavigationLink { CompareView(id: run.id) } label: {
                WeekRow(title: Copy.text("compare.open"), symbol: "arrow.left.arrow.right", detail: run.name)
            }
            .onSheet(row: index, of: runs.count)
        }
    }
}

extension ProtocolDesk {
    /// Every other finished run of the same protocol, newest first.
    func comparable(to run: FollowedRun) -> [FollowedRun] {
        everyRun.filter { $0.id != run.id && $0.run.protocolID == run.run.protocolID && $0.run.isEnded }
            .sorted { $0.run.startedAt > $1.run.startedAt }
    }
}

struct CompareText {
    struct Row: Hashable {
        let title: String?
        let then: String
        let now: String
    }

    private let sessions = SessionText()
    private let calculations = CalculationText()

    static func moment(_ run: FollowedRun) -> String {
        run.run.startedAt.formatted(.dateTime.day().month().year().hour().minute())
    }

    func list(_ lines: [String]) -> String { lines.isEmpty ? Copy.text("compare.nothing") : lines.joined(separator: "\n") }

    func fate(_ fate: RunComparison.Fate) -> String {
        let (key, reason): (String, String?) = switch fate.outcome {
        case .done: ("done", nil)
        case .skipped(let reason): ("skipped", reason)
        case .stopped(let reason): ("stopped", reason)
        case .notReached: ("notReached", nil)
        }
        let attempts = fate.attempts > 1 ? Copy.text("compare.attempts", String(fate.attempts)) : nil
        return [Copy.text("compare.fate.\(key)"), reason, attempts].compactMap(\.self).joined(separator: ", ")
    }

    /// One row for each number that reads differently. If only one run has the calculation, one row
    /// says so.
    func rows(_ difference: RunComparison.ValueDifference) -> [Row] {
        guard let title = (difference.earlier + difference.later).first.map(sessions.title) else { return [] }
        let (then, now) = (values(difference.earlier), values(difference.later))
        if then.isEmpty || now.isEmpty {
            func all(_ values: [(String, String)]) -> String { list(values.map { "\($0.0): \($0.1)" }) }
            return [Row(title: title, then: all(then), now: all(now))]
        }
        let labels = (then + now).map(\.0).reduce(into: [String]()) { if !$0.contains($1) { $0.append($1) } }
        return labels.compactMap { label in
            func side(_ values: [(String, String)]) -> String {
                let found = values.filter { $0.0 == label }.map(\.1)
                return found.isEmpty ? Copy.text("compare.nothing") : found.joined(separator: ", ")
            }
            let row = Row(title: label == title ? title : "\(title). \(label)", then: side(then), now: side(now))
            // They differ only past the last digit shown, which nobody measured.
            return row.then == row.now ? nil : row
        }
    }

    private func values(_ contents: [LogEntry.Content]) -> [(String, String)] {
        contents.flatMap { content -> [(String, String)] in
            switch content {
            case .calculation(let made):
                (made.record.inputs + made.record.results).map { item in
                    let value = calculations.quantities.screen(item.value, field: item.field)
                    let isEstimate = item.isEstimate ? " (\(Copy.text("week.methods.estimate")))" : ""
                    return (calculations.label(item, reagent: made.reagent), value + isEstimate)
                }
            case .reading: [(sessions.title(content), sessions.detail(content) ?? "")]
            case .note, .timer, .step: []
            }
        }
    }
}

/// A name, and what each of the two runs had.
private struct ThenNow: View {
    let row: CompareText.Row

    var body: some View {
        VStack(alignment: .leading, spacing: 4) {
            if let title = row.title { Text(title).font(.headline) }
            side("compare.then", row.then).foregroundStyle(Look.faintInk)
            side("compare.now", row.now)
        }
        .monospacedDigit()
        .frame(maxWidth: .infinity, alignment: .leading)
        .accessibilityElement(children: .combine)
    }

    private func side(_ key: String, _ words: String) -> some View {
        VStack(alignment: .leading, spacing: 1) {
            Text(Copy.text(key)).font(.footnote.weight(.semibold))
            Text(words)
        }
    }
}
