import Foundation

extension RecipeCheck {
    /// What somebody made, for the Notebook. A volume that was worked out from one bottle names that
    /// bottle. If several could have been used, or none is saved, nobody said how much went in, and
    /// only the final concentration is written down.
    func made(_ volume: Volume, label: (Stock) -> String) -> CalculationRecord {
        let items = lines.map { line in
            let uses: [Use] = if case .ready(let uses) = line.finding { uses } else { [] }
            let only = uses.count == 1 ? uses.first : nil
            let source = only.map { label($0.stock) }
            return switch line.amount {
            case .volume(let volume): RecordedItem(.componentVolume, volume, name: line.part.name, source: source)
            case .mass(let mass): RecordedItem(.componentMass, mass, name: line.part.name, source: source)
            case .concentration(let wanted):
                if let volume = only?.volume {
                    RecordedItem(.componentVolume, volume, name: line.part.name, source: source)
                } else {
                    RecordedItem(.finalConcentration, wanted.value, name: line.part.name)
                }
            }
        }
        let isWorkedOut = lines.contains { if case .concentration = $0.amount { true } else { false } }
        return CalculationRecord(
            kind: .recipe, inputs: [RecordedItem(.finalVolume, volume)], formula: isWorkedOut ? Formula.dilutionStockVolume : Formula.recipe,
            results: items, warnings: [])
    }
}
