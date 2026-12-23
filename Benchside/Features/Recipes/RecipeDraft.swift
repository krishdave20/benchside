import Foundation

/// A recipe that is being typed in. No views, so tests reach it.
struct RecipeDraft: Equatable, Identifiable {
    enum Problem: String, Error, CaseIterable { case noName, noVolume, noParts, partWithoutName, badAmount, twin }

    /// One list for both kinds of unit: strengths first, then amounts.
    enum Unit: Hashable, CaseIterable {
        case strength(LabelConcentration.Unit)
        case volume(Volume.Unit)
        case mass(Mass.Unit)

        static let allCases: [Unit] =
            LabelConcentration.Unit.allCases.map(Unit.strength) + [Volume.Unit.microliters, .milliliters].map(Unit.volume)
            + [Mass.Unit.micrograms, .milligrams, .grams].map(Unit.mass)

        var symbol: String {
            switch self {
            case .strength(let unit): unit.rawValue
            case .volume(let unit): unit.rawValue
            case .mass(let unit): unit.rawValue
            }
        }
    }

    struct Part: Equatable, Identifiable {
        var id = UUID()
        var name = ""
        var number = ""
        /// Picked by the person. Until then there is none, so no unit is ever assumed.
        var unit: Unit?

        var isBlank: Bool { name.isBlank && number.isBlank }
    }

    var name = ""
    var volume = ""
    var volumeUnit = Volume.Unit.milliliters
    var parts = [Part()]
    let id: UUID
    let isNew: Bool

    init() {
        id = UUID()
        isNew = true
    }

    init(_ recipe: Recipe, locale: Locale = .autoupdatingCurrent) {
        id = recipe.id
        isNew = false
        name = recipe.name
        volumeUnit = recipe.volume.value(in: .milliliters) < 1 - 1e-9 ? .microliters : .milliliters
        volume = Self.text(recipe.volume.value(in: volumeUnit), locale)
        parts = recipe.parts.map { part in
            let (number, unit): (Double, Unit) =
                switch part.amount {
                case .concentration(let label): (label.number, .strength(label.unit))
                case .volume(let volume):
                    volume.value(in: .milliliters) < 1 - 1e-9
                        ? (volume.value(in: .microliters), .volume(.microliters)) : (volume.value(in: .milliliters), .volume(.milliliters))
                case .mass(let mass):
                    if mass.value(in: .grams) >= 1 - 1e-9 { (mass.value(in: .grams), .mass(.grams)) }
                    else if mass.value(in: .milligrams) >= 1 - 1e-9 { (mass.value(in: .milligrams), .mass(.milligrams)) }
                    else { (mass.value(in: .micrograms), .mass(.micrograms)) }
                }
            return Part(id: part.id, name: part.name, number: Self.text(number, locale), unit: unit)
        }
    }

    /// Twelve digits, so that 0.3 does not come back as 0.300000000000004.
    private static func text(_ number: Double, _ locale: Locale) -> String {
        NumberEntry.text(Double(String(format: "%.12g", number)) ?? number, locale: locale)
    }

    func recipe(among others: [Recipe], locale: Locale = .autoupdatingCurrent) throws -> Recipe {
        guard let name = name.nilIfBlank else { throw Problem.noName }
        guard let made = NumberEntry.read(volume, locale: locale), made > 0, made.isFinite else { throw Problem.noVolume }
        let typed = parts.filter { !$0.isBlank }
        guard !typed.isEmpty else { throw Problem.noParts }
        let parts = try typed.map { part in
            guard let name = part.name.nilIfBlank else { throw Problem.partWithoutName }
            guard let number = NumberEntry.read(part.number, locale: locale), number > 0, number.isFinite, let unit = part.unit
            else { throw Problem.badAmount }
            let amount: Recipe.Amount
            switch unit {
            case .strength(let unit):
                guard let label = try? LabelConcentration(number, unit) else { throw Problem.badAmount }
                amount = .concentration(label)
            case .volume(let unit): amount = .volume(Volume(number, unit))
            case .mass(let unit): amount = .mass(Mass(number, unit))
            }
            return Recipe.Part(id: part.id, name: name, amount: amount)
        }
        guard !others.contains(where: { $0.id != id && $0.name.localizedCaseInsensitiveCompare(name) == .orderedSame })
        else { throw Problem.twin }
        return Recipe(id: id, name: name, volume: Volume(made, volumeUnit), parts: parts)
    }
}
