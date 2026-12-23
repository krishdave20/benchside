import SwiftUI

/// "That looks off", in one quiet line. Nothing if nothing does.
struct LooksOffLine: View {
    let found: [LooksOff]

    var body: some View {
        if !found.isEmpty {
            Label(LooksOffText().line(found), systemImage: Self.symbol)
                .font(.callout)
                .padding(.vertical, 2)
                .accessibilityElement(children: .ignore)
                .accessibilityLabel(LooksOffText().line(found, spoken: true))
        }
    }

    static let symbol = "eyes"
}

struct LooksOffText {
    var calculations = CalculationText()

    func line(_ found: [LooksOff], spoken: Bool = false) -> String {
        ([Copy.text("looksOff.lead")] + found.map { reason($0, spoken: spoken) }).joined(separator: " ")
    }

    private func reason(_ found: LooksOff, spoken: Bool) -> String {
        func volume(_ volume: Volume, _ precision: QuantityText.Precision) -> String {
            spoken
                ? calculations.quantities.spoken(.volume(volume), field: .volume, precision: precision)
                : calculations.quantities.screen(.volume(volume), field: .volume, precision: precision)
        }
        switch found {
        case .belowEveryPipette(let items):
            let each = items.map { item in
                if case .volume(let small) = item.value { "\(calculations.label(item)), \(volume(small, .result))" } else { calculations.label(item) }
            }
            return Copy.text("looksOff.small", each.joined(separator: "; "))
        case .overfills(let total, let largest):
            return Copy.text("looksOff.full", volume(total, .result), volume(largest, .input))
        }
    }
}
