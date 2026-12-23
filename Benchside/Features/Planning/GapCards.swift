import SwiftUI

/// What fits in the next wait, and what may only have to be made once. Each shows only if there is
/// something to say.
struct GapCards: View {
    let day: DayBook.Day
    @Environment(DayBook.self) private var book
    private let text = PlanText()

    var body: some View {
        let names = Dictionary(uniqueKeysWithValues: day.rows.map { ($0.id, $0.name) })
        if let look = book.gapLook(day) { gap(look, names) }
        let shared = book.sharedWork(day)
        if !shared.isEmpty { batch(shared, names) }
    }

    private func gap(_ look: DayBook.GapLook, _ names: [UUID: String]) -> some View {
        VStack(alignment: .leading, spacing: 14) {
            heading("gap.title")
            VStack(alignment: .leading, spacing: 2) {
                Text(text.range(look.gap.start, look.gap.end, in: day))
                    .font(Look.number(.headline)).monospacedDigit().foregroundStyle(Look.accent)
                Text(Copy.text("gap.while", names[look.gap.job] ?? "", look.gap.step))
            }
            .accessibilityElement(children: .combine)
            ForEach(look.filling.fits, id: \.id) { fit in
                VStack(alignment: .leading, spacing: 2) {
                    Text(names[fit.id] ?? "").font(Look.title(.headline))
                    Text(fit.steps.joined(separator: "\n")).foregroundStyle(Look.faintInk)
                    if fit.seconds > 0 {
                        Text(text.minutes(fit.seconds)).font(Look.number(.subheadline)).monospacedDigit()
                            .accessibilityLabel(text.spokenMinutes(fit.seconds))
                    } else {
                        Text(Copy.text("gap.starts")).font(.subheadline)
                    }
                }
                .accessibilityElement(children: .combine)
            }
            if look.filling.fits.isEmpty { Text(Copy.text("gap.none")) }
            if !look.filling.untimed.isEmpty {
                VStack(alignment: .leading, spacing: 4) {
                    Label(Copy.text("gap.untimed"), systemImage: "questionmark.circle").font(.headline)
                    ForEach(look.filling.untimed, id: \.id) { Text(Copy.text("break.step", names[$0.id] ?? "", $0.step)) }
                }
            }
            Text(Copy.text("gap.scope")).font(.footnote).foregroundStyle(Look.faintInk)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .sketchCard()
    }

    private func batch(_ shared: [SharedWork], _ names: [UUID: String]) -> some View {
        VStack(alignment: .leading, spacing: 14) {
            heading("batch.title")
            ForEach(shared, id: \.self) { item in
                VStack(alignment: .leading, spacing: 2) {
                    Text(item.name).font(Look.title(.headline))
                    ForEach(Array(item.uses.enumerated()), id: \.offset) { _, use in
                        line(use, names[use.id] ?? "")
                    }
                }
                .accessibilityElement(children: .combine)
            }
            Text(Copy.text("batch.check")).font(.footnote).foregroundStyle(Look.faintInk)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .sketchCard()
    }

    @ViewBuilder private func line(_ use: SharedWork.Use, _ name: String) -> some View {
        let amount = use.material.map { ProtocolText().material($0) } ?? ""
        if amount.isEmpty {
            Text(name).foregroundStyle(Look.faintInk)
        } else {
            let spoken = use.material.map { ProtocolText().material($0, spoken: true) } ?? ""
            Text(Copy.text("break.step", name, amount)).monospacedDigit().foregroundStyle(Look.faintInk)
                .accessibilityLabel(Copy.text("break.step", name, spoken))
        }
    }

    private func heading(_ key: String) -> some View {
        Text(Copy.text(key)).font(Look.title(.title3)).accessibilityAddTraits(.isHeader)
    }
}
