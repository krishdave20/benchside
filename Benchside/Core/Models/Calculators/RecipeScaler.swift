struct RecipeItem: Hashable, Sendable {
    enum Amount: Hashable, Sendable {
        case mass(Mass)
        case volume(Volume)
    }
    let name: String
    let amount: Amount
}

enum RecipeScaler {
    /// Scales every item from the recipe's volume to a new one.
    static func scale(
        _ items: [RecipeItem], from recipeVolume: Volume, to finalVolume: Volume,
        pipetting: PipettingSettings = .appDefault
    ) throws -> Calculation<[RecipeItem]> {
        guard !items.isEmpty else { throw CalculationError.emptyList(.components) }
        try Check.positive(recipeVolume, .recipeVolume)
        try Check.positive(finalVolume, .finalVolume)
        var liquids = Volume(0, .liters)
        for item in items {
            switch item.amount {
            case .mass(let mass): try Check.positive(mass, .componentMass)
            case .volume(let volume):
                try Check.positive(volume, .componentVolume)
                liquids = liquids + volume
            }
        }
        _ = try Check.remainder(of: recipeVolume, .recipeVolume, after: liquids, .components)

        let factor = finalVolume / recipeVolume
        let scaled = items.map { item in
            switch item.amount {
            case .mass(let mass): RecipeItem(name: item.name, amount: .mass(mass * factor))
            case .volume(let volume): RecipeItem(name: item.name, amount: .volume(volume * factor))
            }
        }
        return try Calculation(
            .recipe, output: scaled,
            inputs: items.map(\.recorded)
                + [RecordedItem(.recipeVolume, recipeVolume), RecordedItem(.finalVolume, finalVolume)],
            formula: Formula.recipe, results: scaled.map(\.recorded),
            warnings: pipetting.warnings(
                for: scaled.compactMap { item in
                    guard case .volume(let volume) = item.amount else { return nil }
                    return (.componentVolume, item.name, volume)
                }))
    }
}

extension RecipeItem {
    fileprivate var recorded: RecordedItem {
        switch amount {
        case .mass(let mass): RecordedItem(.componentMass, mass, name: name)
        case .volume(let volume): RecordedItem(.componentVolume, volume, name: name)
        }
    }
}
