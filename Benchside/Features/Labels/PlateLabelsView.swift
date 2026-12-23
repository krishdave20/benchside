import SwiftUI

/// The samples of a plate as a list to copy onto caps. The ticks are kept with the plate.
struct PlateLabelsView: View {
    let id: UUID
    @Environment(ItemKeeper<PlateSheet>.self) private var plates

    var body: some View {
        let samples = plates[id]?.map.samples ?? []
        List {
            ForEach(Array(samples.enumerated()), id: \.element.id) { index, sample in
                CapRow(cap: sample.name, isDone: plates[id]?.isCapped(sample) ?? false) { tap(sample) }
                    .onSheet(row: index, of: samples.count, hasIcon: false)
            }
        }
        .inkList()
        .navigationTitle(Copy.text("labels.title"))
        .navigationBarTitleDisplayMode(.inline)
        .buzzes(.selection, trigger: plates[id]?.capped)
    }

    private func tap(_ sample: PlateMap.Sample) {
        guard var sheet = plates[id] else { return }
        sheet.tapCap(sample)
        plates.put(sheet)
    }
}

/// One cap to write on, crossed out once it is done.
struct CapRow: View {
    let cap: String
    let isDone: Bool
    let tap: () -> Void

    var body: some View {
        Button(action: tap) {
            HStack {
                Text(cap)
                    .font(Look.number(.title2))
                    .monospacedDigit()
                    .strikethrough(isDone)
                    .foregroundStyle(isDone ? Look.faintInk : Look.ink)
                    .multilineTextAlignment(.leading)
                Spacer(minLength: 8)
                if isDone { Image(systemName: "checkmark").font(.headline) }
            }
            .frame(minHeight: 44)
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .accessibilityAddTraits(isDone ? .isSelected : [])
    }
}
