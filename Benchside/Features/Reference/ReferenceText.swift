import Foundation

/// Turns an entry into words: for the screen, for VoiceOver and speech, and for a copy.
struct ReferenceText {
    var quantities = QuantityText()

    func label(_ kind: ReferenceFact.Kind) -> String { Copy.text("reference.fact.\(kind.rawValue)") }

    func screen(_ value: ReferenceFact.Value) -> String { text(value, spoken: false) }

    /// Full unit names, and formulas letter by letter.
    func spoken(_ value: ReferenceFact.Value) -> String { text(value, spoken: true) }

    private func text(_ value: ReferenceFact.Value, spoken: Bool) -> String {
        switch value {
        case .text(let text, let said): spoken ? said ?? text : text
        case .formula(let formula): spoken ? self.spoken(formula) : formula.screen
        case .mass(let mass): self.mass(mass, spoken: spoken)
        case .computed(let sum): mass(sum.molarMass, spoken: spoken)
        case .range(let low, let high): Copy.text("reference.range", "\(low)", "\(high)")
        }
    }

    private func mass(_ mass: MolarMass, spoken: Bool) -> String {
        spoken ? quantities.spoken(mass.recorded, field: .molarMass) : quantities.screen(mass.recorded, field: .molarMass)
    }

    func spoken(_ formula: ChemicalFormula) -> String {
        formula.spoken(
            open: Copy.text("reference.say.open"), close: Copy.text("reference.say.close"), with: Copy.text("reference.say.with"))
    }

    /// A formula that was typed has no name, so its name is the formula.
    func spokenName(_ entry: ReferenceEntry) -> String {
        if case .computed(let sum)? = entry.facts.first?.value { spoken(sum.formula) } else { entry.name }
    }

    func source(_ source: ReferenceSource) -> String { Copy.text("reference.source", source.name) }

    func problem(_ problem: ChemicalFormula.Problem) -> String {
        switch problem {
        case .empty, .misplacedNumber: Copy.text("reference.cannotRead.number")
        case .tooLong: Copy.text("reference.cannotRead.tooLong")
        case .unmatchedBracket: Copy.text("reference.cannotRead.bracket")
        case .charge: Copy.text("reference.cannotRead.charge")
        case .needsCapitals: Copy.text("reference.cannotRead.capitals")
        case .unknownSymbol(let symbol): Copy.text("reference.cannotRead.symbol", symbol)
        case .unexpected(let character): Copy.text("reference.cannotRead.character", character)
        case .noStandardWeight(let element): Copy.text("reference.noWeight", element)
        }
    }

    /// "2 × Cl, 35.45 each", one line per element.
    func working(_ part: FormulaMass.Part, spoken: Bool = false) -> String {
        Copy.text(
            spoken ? "reference.working.spoken" : "reference.working", "\(part.count)",
            spoken ? part.element.name : part.element.symbol, part.weight.printed)
    }

    /// Which numbers stand in for a range. Nil if none do.
    func varying(_ sum: FormulaMass) -> String? {
        sum.varying.isEmpty ? nil : Copy.text("reference.varying", sum.varying.map(\.name).formatted(.list(type: .and)))
    }

    /// The whole entry with its sources, for the clipboard or a note.
    func copy(_ entry: ReferenceEntry) -> String {
        ([entry.name] + entry.facts.flatMap { fact in
            ["\(label(fact.kind)): \(screen(fact.value))", source(fact.source)]
        }).reduce(into: [String]()) { lines, line in
            // Two facts from one place name it once.
            if let same = lines.lastIndex(of: line) { lines.remove(at: same) }
            lines.append(line)
        }.joined(separator: "\n")
    }
}
