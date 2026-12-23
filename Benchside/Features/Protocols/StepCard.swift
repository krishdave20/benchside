import SwiftUI

/// The number, name, notes and settings of one step.
struct StepCard: View {
    let step: ProtocolStep
    let number: Int
    private let text = ProtocolText()

    var body: some View {
        HStack(alignment: .firstTextBaseline, spacing: 12) {
            StepNumber(number: number)
            VStack(alignment: .leading, spacing: 6) {
                Text(step.name).font(.headline)
                if !step.notes.isBlank { Text(step.notes).font(.subheadline).foregroundStyle(Look.faintInk) }
                let facts = text.facts(step)
                if !facts.isEmpty { FactRow(facts: facts) }
            }
            .multilineTextAlignment(.leading)
            Spacer(minLength: 0)
        }
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(text.spoken(step, number: number))
    }
}

struct StepNumber: View {
    let number: Int

    var body: some View {
        Text(String(number)).font(Look.number(.title3)).monospacedDigit().foregroundStyle(Look.accent)
            .frame(minWidth: 26, alignment: .trailing)
            .accessibilityHidden(true)
    }
}

/// Side by side if they fit, and stacked if the text is large.
struct FactRow: View {
    let facts: [ProtocolText.Fact]
    var style = Font.TextStyle.subheadline

    var body: some View {
        ViewThatFits(in: .horizontal) {
            HStack(spacing: 14) { labels }
            VStack(alignment: .leading, spacing: 4) { labels }
        }
    }

    private var labels: some View {
        ForEach(facts) { fact in
            Label(fact.screen, systemImage: fact.symbol)
                .font(Look.number(style))
                .monospacedDigit()
                .labelStyle(FactLabelStyle())
                .accessibilityLabel(fact.spoken)
        }
    }
}

struct FactLabelStyle: LabelStyle {
    func makeBody(configuration: Configuration) -> some View {
        HStack(alignment: .firstTextBaseline, spacing: 5) {
            configuration.icon.foregroundStyle(Look.accent)
            configuration.title
        }
    }
}

/// A problem in words, with a symbol so that color is not the only sign.
struct ProblemLabel: View {
    let text: String

    var body: some View {
        Label(text, systemImage: "exclamationmark.triangle.fill")
            .font(.headline)
            .symbolRenderingMode(.multicolor)
    }
}
