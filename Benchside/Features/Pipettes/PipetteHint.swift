import SwiftUI

/// Under a volume: the pipette that takes it, or each one if several do. Nothing if none was entered
/// or none fits.
struct PipetteHint: View {
    let item: RecordedItem
    /// What the volume is of, for VoiceOver.
    let label: String
    let kit: BenchKit

    private let text = PipetteText()

    var body: some View {
        let fitting = kit.pipettes(for: item)
        if !fitting.isEmpty {
            // One under the other once the words need the width.
            ViewThatFits(in: .horizontal) {
                HStack(spacing: 10) { choices(fitting) }
                VStack(alignment: .leading, spacing: 6) { choices(fitting) }
            }
            .font(.system(.subheadline, design: .rounded, weight: .semibold))
            .accessibilityElement(children: .ignore)
            .accessibilityLabel(Copy.text("pipette.hint", label, words(fitting)))
        }
    }

    @ViewBuilder private func choices(_ fitting: [Pipette]) -> some View {
        ForEach(Array(fitting.enumerated()), id: \.element.id) { index, pipette in
            if index > 0 { Text(Copy.text("pipette.or")).foregroundStyle(Look.faintInk) }
            PipetteTag(color: pipette.color, words: text.label(pipette, among: kit.pipettes))
        }
    }

    private func words(_ fitting: [Pipette]) -> String {
        fitting.map { text.label($0, among: kit.pipettes, spoken: true) }.joined(separator: ", \(Copy.text("pipette.or")) ")
    }
}

/// The drawing and the words that go with it.
private struct PipetteTag: View {
    let color: Pipette.Color?
    let words: String
    @ScaledMetric(relativeTo: .subheadline) private var height = 38

    var body: some View {
        HStack(spacing: 6) {
            PipetteDrawing(color: color).frame(height: height)
            Text(words)
        }
    }
}
