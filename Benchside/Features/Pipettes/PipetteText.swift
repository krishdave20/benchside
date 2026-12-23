import Foundation

/// Words for a pipette.
struct PipetteText {
    var quantities = QuantityText()

    func color(_ color: Pipette.Color) -> String { Copy.text("pipette.color.\(color.rawValue)") }

    /// "2 to 20 µL", with one unit for both ends, as it is printed on the pipette.
    func range(_ pipette: Pipette, spoken: Bool = false) -> String {
        let unit = Self.unit(pipette)
        return Copy.text(
            "pipette.range", quantities.number(pipette.smallest.value(in: unit)),
            quantities.with(unit: unit.rawValue, quantities.number(pipette.largest.value(in: unit)), spoken: spoken))
    }

    /// Up to a milliliter, pipettes are marked in µL.
    static func unit(_ pipette: Pipette) -> Volume.Unit {
        pipette.largest.value(in: .microliters) > 1000 * (1 + 1e-9) ? .milliliters : .microliters
    }

    /// "P20, yellow". It has the range instead if there is no name, and as well if another pipette
    /// has the same name.
    func label(_ pipette: Pipette, among all: [Pipette] = [], spoken: Bool = false) -> String {
        let hasTwin = all.contains { $0.id != pipette.id && $0.name?.lowercased() == pipette.name?.lowercased() }
        let range = pipette.name == nil || hasTwin ? range(pipette, spoken: spoken) : nil
        return [pipette.name, range, pipette.color.map(color)].compactMap(\.self).joined(separator: ", ")
    }

    /// Everything about it, for the list.
    func full(_ pipette: Pipette, spoken: Bool = false) -> String {
        [pipette.name, range(pipette, spoken: spoken), pipette.color.map(color)].compactMap(\.self).joined(separator: ", ")
    }

    /// Each pipette that takes the volume, as VoiceOver says it. Nil if there is none.
    func names(for item: RecordedItem, in kit: BenchKit) -> String? {
        let names = kit.pipettes(for: item).map { label($0, among: kit.pipettes, spoken: true) }
        return names.isEmpty ? nil : names.joined(separator: ", \(Copy.text("pipette.or")) ")
    }

    func problem(_ problem: PipetteDraft.Problem) -> String { Copy.text("pipette.problem.\(problem.rawValue)") }
}
