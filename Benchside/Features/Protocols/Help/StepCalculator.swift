import Foundation

extension StepCalculation {
    /// Nil for a master mix, which has a page of its own.
    var calculator: Calculator? { Calculator(rawValue: tool.rawValue) }

    var title: String { calculator.map { Copy.text("calc.name.\($0.rawValue)") } ?? Copy.text("mix.title") }

    /// The calculator with the step's own numbers in it, and every other field empty.
    @MainActor func form(in defaults: UserDefaults = .standard) -> CalculatorForm? {
        guard let calculator else { return nil }
        var form = CalculatorForm(calculator, remembering: CalculatorForm.last(calculator, in: defaults), usual: .saved(in: defaults))
        form.fill(known)
        return form
    }
}

extension CalculatorForm {
    /// Puts in what is known, as if it was typed. A value the form has no field or unit for is left out.
    mutating func fill(_ known: [Field: RecordedValue], locale: Locale = .autoupdatingCurrent) {
        let typed = lines.compactMap { line in known[line.field].flatMap { Self.typed($0, on: line, locale) }.map { (line, $0) } }
        // All the units first, because changing one can empty the other field.
        for (line, entry) in typed { if let unit = entry.unit { setUnit(unit, for: line) } }
        for (line, entry) in typed { setText(entry.text, for: line.field) }
    }

    private static func typed(_ value: RecordedValue, on line: FormLine, _ locale: Locale) -> (text: String, unit: UnitChoice?)? {
        switch value {
        case .count(let count): return (String(count), nil)
        case .ratio(let ratio): return (NumberEntry.text(ratio, locale: locale), nil)
        default: break
        }
        guard let quantity = value.quantity else { return nil }
        let kind = String(describing: type(of: quantity))
        let options = line.units.filter { $0.kind == kind }.compactMap { unit -> (number: Double, unit: UnitChoice)? in
            guard let scale = unit.value(1).quantity?.baseValue, scale > 0 else { return nil }
            // A unit like µL is a millionth of the base, which leaves crumbs such as 49.99999999.
            let number = quantity.baseValue / scale
            return (Double(String(format: "%.10g", number)) ?? number, unit)
        }
        // The unit with the plainest number: 50 mM, and not 0.05 M or 50000 µM.
        func effort(_ number: Double) -> Int { NumberEntry.text(number, locale: locale).count + (number < 1 ? 2 : 0) }
        return options.min { effort($0.number) < effort($1.number) }.map { (NumberEntry.text($0.number, locale: locale), $0.unit) }
    }
}
