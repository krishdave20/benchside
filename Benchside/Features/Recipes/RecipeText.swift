import Foundation

/// Words for a recipe and what the shelf has for it.
struct RecipeText {
    private var quantities = QuantityText()

    func volume(_ volume: Volume, spoken: Bool = false, isResult: Bool = false) -> String {
        let precision: QuantityText.Precision = isResult ? .result : .input
        return spoken
            ? quantities.spoken(.volume(volume), field: .volume, precision: precision)
            : quantities.screen(.volume(volume), field: .volume, precision: precision)
    }

    func amount(_ amount: Recipe.Amount, spoken: Bool = false) -> String {
        switch amount {
        case .concentration(let label): StockText().concentration(label, spoken: spoken)
        case .volume(let volume): self.volume(volume, spoken: spoken, isResult: true)
        case .mass(let mass):
            spoken
                ? quantities.spoken(.mass(mass), field: .mass, precision: .result)
                : quantities.screen(.mass(mass), field: .mass, precision: .result)
        }
    }

    /// "100 µL of Kan, 50 mg/mL, Box A"
    func use(_ use: RecipeCheck.Use, places: LocationList, spoken: Bool = false) -> String {
        let label = StockText(places: places).label(use.stock, spoken: spoken)
        return use.volume.map { Copy.text("recipe.use", volume($0, spoken: spoken, isResult: true), label) } ?? label
    }

    /// Why a part cannot be done from the shelf. Nil if it can.
    func problem(_ line: RecipeCheck.Line, spoken: Bool = false) -> String? {
        func labels(_ stocks: [Stock]) -> String {
            stocks.compactMap { StockText().strength($0, spoken: spoken) }.formatted(.list(type: .and))
        }
        return switch line.finding {
        case .ready: nil
        case .notSaved: Copy.text("recipe.notSaved")
        case .tooWeak(let stocks): Copy.text("recipe.tooWeak", labels(stocks))
        case .otherUnits(let stocks): Copy.text("recipe.otherUnits", labels(stocks))
        case .noStrength: Copy.text("recipe.noStrength")
        }
    }

    /// One line for the list of recipes.
    func summary(_ check: RecipeCheck) -> String {
        if !check.missing.isEmpty {
            return Copy.text("recipe.missing", check.missing.map(\.part.name).formatted(.list(type: .and)))
        }
        return Copy.text(check.isOverfull ? "recipe.overfull" : "recipe.ready")
    }
}
