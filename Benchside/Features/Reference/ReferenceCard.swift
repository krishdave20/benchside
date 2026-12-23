import SwiftUI

/// One entry of the book: the answer in large type, the rest under it, and who says so.
struct ReferenceCard: View {
    let entry: ReferenceEntry
    private let text = ReferenceText()

    var body: some View {
        VStack(alignment: .leading, spacing: 18) {
            Text(entry.name)
                .font(Look.title(.title2))
                .accessibilityLabel(text.spokenName(entry))
                .accessibilityAddTraits(.isHeader)
            ForEach(Array(entry.facts.enumerated()), id: \.offset) { index, fact in
                FactLine(fact: fact, isMain: index == 0 || fact.kind == .molarMass, showsSource: isLastFromSource(index))
                if case .computed(let sum) = fact.value { Working(sum: sum) }
            }
        }
        .sketchCard()
    }

    /// Facts in a row from one place name it once, under the last of them.
    private func isLastFromSource(_ index: Int) -> Bool {
        let next = index + 1
        return next == entry.facts.count || entry.facts[next].source != entry.facts[index].source
    }
}

private struct FactLine: View {
    let fact: ReferenceFact
    let isMain: Bool
    let showsSource: Bool
    @ScaledMetric(relativeTo: .largeTitle) private var largeSize = 44
    private let text = ReferenceText()

    var body: some View {
        VStack(alignment: .leading, spacing: 4) {
            Text(text.label(fact.kind)).font(.subheadline.weight(.semibold)).foregroundStyle(Look.faintInk)
            Text(text.screen(fact.value))
                .font(font)
                .monospacedDigit()
                .minimumScaleFactor(0.5)
                .fixedSize(horizontal: false, vertical: true)
                .textSelection(.enabled)
            if showsSource { Text(text.source(fact.source)).font(.footnote).foregroundStyle(Look.faintInk) }
        }
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(text.label(fact.kind))
        // Always said with the fact, even where the screen names it once for several.
        .accessibilityValue("\(text.spoken(fact.value)). \(text.source(fact.source))")
    }

    private var font: Font {
        // A definition is a sentence, and a sentence at this size fills the screen.
        if fact.kind == .definition { return .title3 }
        return isMain ? .system(size: largeSize, weight: .heavy, design: .rounded) : Look.number(.title3)
    }
}

/// How a molar mass was added up.
private struct Working: View {
    let sum: FormulaMass
    private let text = ReferenceText()

    var body: some View {
        VStack(alignment: .leading, spacing: 6) {
            ForEach(sum.parts, id: \.element.symbol) { part in
                Text(text.working(part))
                    .font(.system(.body, design: .rounded))
                    .monospacedDigit()
                    .accessibilityLabel(text.working(part, spoken: true))
            }
            if let varying = text.varying(sum) { Text(varying).font(.footnote).foregroundStyle(Look.faintInk).padding(.top, 4) }
        }
    }
}
