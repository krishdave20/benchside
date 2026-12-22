import Lexicon

/// The exact chemical being weighed. Salts and hydrates of one reagent weigh differently.
struct WeighedForm: Hashable, Sendable {
    let name: String
    let molarMass: MolarMass
    /// Nil when the user typed the number.
    let source: String?

    init(name: String, molarMass: MolarMass, source: String? = nil) {
        self.name = name
        self.molarMass = molarMass
        self.source = source
    }

    /// Takes the weight from the lexicon. Throws `chooseForm` with the options if there are
    /// several and none was named, so the app asks which one is in the bottle.
    init(term: Term, form: String? = nil) throws {
        let forms = term.chemicalForms
        guard !forms.isEmpty else {
            throw CalculationError.noMolecularWeight(reagent: term.canonical)
        }
        let chosen = form.map { name in forms.filter { $0.name == name } } ?? forms
        guard let match = chosen.first, chosen.count == 1 else {
            throw CalculationError.chooseForm(reagent: term.canonical, options: forms.map(\.name))
        }
        self.init(
            name: match.name == term.canonical ? match.name : "\(term.canonical), \(match.name)",
            molarMass: MolarMass(match.molecularWeight.gramsPerMole, .gramsPerMole),
            source: match.source)
    }

    var recorded: RecordedItem {
        RecordedItem(.molarMass, molarMass, name: name, source: source)
    }
}
