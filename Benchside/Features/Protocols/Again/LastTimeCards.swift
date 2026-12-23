import SwiftUI

/// The calculations and separate timers of an earlier run.
struct LastTimeCards: View {
    let last: LastTime
    /// False while looking it over. Timers start once the run has.
    let canStart: Bool
    @Environment(TimerBoard.self) private var board
    @State private var started: Set<Int> = []
    @State private var hasFailed = false
    private let text = SessionText()

    var body: some View {
        UsedBottles(bottles: last.bottles ?? [], title: "getout.lastTime")
        if !last.calculations.isEmpty {
            heading("again.calculations", "again.calculations.body")
            ForEach(last.calculations, id: \.self) { made in
                VStack(alignment: .leading, spacing: 12) {
                    RecordView(record: made.record, reagent: made.reagent)
                    if let bottle = made.bottle { Text(Copy.text("entry.bottle", bottle.name)) }
                }
                .sketchCard()
            }
        }
        if !last.timers.isEmpty {
            heading("again.timers", "again.timers.body")
            ForEach(Array(last.timers.enumerated()), id: \.offset) { index, timer in row(timer, index) }
            if hasFailed { ProblemLabel(text: Copy.text("again.timer.failed")) }
        }
    }

    private func heading(_ title: String, _ body: String) -> some View {
        VStack(alignment: .leading, spacing: 4) {
            Text(Copy.text(title)).font(Look.title(.title3)).accessibilityAddTraits(.isHeader)
            Text(Copy.text(body)).foregroundStyle(Look.faintInk)
        }
    }

    private func row(_ timer: LastTime.OwnTimer, _ index: Int) -> some View {
        let name = text.timers.name(timer.name)
        return VStack(alignment: .leading, spacing: 10) {
            Text(name).font(.headline)
            FactRow(facts: [ProtocolText().timer(timer.program)])
            if canStart {
                Button {
                    do {
                        _ = try board.start(name: timer.name, program: timer.program)
                        started.insert(index)
                        hasFailed = false
                    } catch { hasFailed = true }
                } label: {
                    Label(
                        Copy.text(started.contains(index) ? "entry.timer.started" : "protocol.run.timer"),
                        systemImage: started.contains(index) ? "checkmark" : "timer"
                    ).frame(maxWidth: .infinity)
                }
                .buttonStyle(InkButtonStyle())
                .disabled(started.contains(index))
                .accessibilityLabel(Copy.text(started.contains(index) ? "entry.timer.started" : "again.timer.start", name))
            }
        }
        .sketchCard()
    }
}

/// The numbers from last time, while following the repeat.
struct LastTimeSheet: View {
    let last: LastTime
    @Environment(\.dismiss) private var dismiss

    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(alignment: .leading, spacing: 18) { LastTimeCards(last: last, canStart: true) }
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .padding(20)
            }
            .background { PageBackground() }
            .foregroundStyle(Look.ink)
            .navigationTitle(SessionText().moment(last.startedAt))
            .navigationBarTitleDisplayMode(.inline)
            .toolbar { ToolbarItem(placement: .confirmationAction) { Button(Copy.text("protocol.done")) { dismiss() } } }
        }
        .tint(Look.accent)
    }
}
