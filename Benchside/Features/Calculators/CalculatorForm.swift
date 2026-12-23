import Foundation
import Lexicon

/// What has been typed into one calculator, and what it comes to. No views, so tests reach it.
struct CalculatorForm: Equatable {
    enum Outcome: Equatable {
        /// Still to fill in. Nothing is wrong yet.
        case incomplete
        case unreadable(Field)
        case refused(CalculationError)
        case done(CalculationRecord)
    }

    /// The part that is remembered between visits.
    struct Entries: Codable, Equatable {
        var text: [String: String] = [:]
        var units: [String: String] = [:]
        var choice: String?
        /// The saved bottle that the stock concentration came from.
        var bottle: Stock?
        /// The enzymes or ingredients. Nil in what an older version saved, and without a list.
        var rows: [Row]?
    }

    /// One enzyme or ingredient.
    struct Row: Codable, Equatable, Identifiable {
        let id: Int
        var name = ""
        var text: [String: String] = [:]
        var units: [String: String] = [:]

        var isBlank: Bool { name.isBlank && text.values.allSatisfy(\.isBlank) }
    }

    let calculator: Calculator
    var entries = Entries()

    init(_ calculator: Calculator, remembering last: Entries? = nil) {
        self.calculator = calculator
        // Units carry over, since a lab uses the same ones. Numbers do not, because an old number
        // in a new calculation is easy to miss.
        entries.units = last?.units ?? [:]
        if hasRows { entries.rows = [Row(id: 0)] }
        if hasMolecule { entries.choice = NucleicAcid.dsDNA.rawValue }
    }

    private var hasMolecule: Bool { calculator == .dnaConcentration || calculator == .dnaAmount }

    var lines: [FormLine] { calculator.lines(picked: entries.choice) }
    var isEmpty: Bool { entries.text.values.allSatisfy(\.isEmpty) && rows.allSatisfy(\.isBlank) }

    // MARK: Filling in

    func text(_ field: Field) -> String { entries.text[field.rawValue] ?? "" }
    mutating func setText(_ text: String, for field: Field) {
        putBottleBackIfChanged { $0.entries.text[field.rawValue] = text }
    }

    mutating func pick(_ choice: String?) {
        // Another antibiotic is another bottle. Its concentration must not stay behind.
        if choice != entries.choice { putBottleBack() }
        entries.choice = choice
    }

    mutating func clear() {
        entries.text = [:]
        entries.bottle = nil
        if hasRows { entries.rows = [Row(id: 0)] }
    }

    func unit(_ line: FormLine) -> UnitChoice? {
        line.units.first { $0.symbol == entries.units[line.field.rawValue] } ?? line.units.first
    }

    mutating func setUnit(_ unit: UnitChoice, for line: FormLine) {
        putBottleBackIfChanged { $0.changeUnit(unit, for: line) }
    }

    private mutating func changeUnit(_ unit: UnitChoice, for line: FormLine) {
        entries.units[line.field.rawValue] = unit.symbol
        guard calculator.matchedFields.contains(line.field) else { return }
        for other in lines where other.field != line.field && calculator.matchedFields.contains(other.field) {
            guard self.unit(other)?.kind != unit.kind else { continue }
            // Its number was meant in the old unit, so it goes too.
            entries.units[other.field.rawValue] = unit.symbol
            entries.text[other.field.rawValue] = ""
        }
    }

    // MARK: The answer

    func outcome(lexicon: LabLexicon, locale: Locale = .autoupdatingCurrent) -> Outcome {
        var form = FormValues(choice: entries.choice)
        var isMissing = false
        for line in lines {
            let text = text(line.field).trimmingCharacters(in: .whitespaces)
            if case .choice = line.entry {
                isMissing = isMissing || entries.choice == nil
            } else if text.isEmpty {
                isMissing = isMissing || !line.isOptional
            } else if let value = value(line, text, locale, unit: unit(line)) {
                form.values[line.field] = value
            } else {
                return .unreadable(line.field)
            }
        }
        for row in filledRows {
            var values: [Field: RecordedValue] = [:]
            for line in calculator.rowLines {
                let text = (row.text[line.field.rawValue] ?? "").trimmed
                guard !text.isEmpty else {
                    isMissing = true
                    continue
                }
                guard let value = value(line, text, locale, unit: unit(line, row: row.id)) else { return .unreadable(line.field) }
                values[line.field] = value
            }
            form.rows.append(.init(name: name(row), values: values))
        }
        guard !isMissing, !hasRows || !form.rows.isEmpty else { return .incomplete }
        do {
            return .done(namingBottle(in: try calculator.run(form, lexicon: lexicon)))
        } catch let error as CalculationError {
            return .refused(error)
        } catch {
            return .incomplete
        }
    }

    private func value(_ line: FormLine, _ text: String, _ locale: Locale, unit: UnitChoice?) -> RecordedValue? {
        switch line.entry {
        case .number: NumberEntry.read(text, locale: locale).flatMap { unit?.value($0) }
        case .count: NumberEntry.count(text, locale: locale).map { .count($0) }
        case .ratio: NumberEntry.read(text, locale: locale).map { .ratio($0) }
        case .sequence: .text(text)
        case .choice: nil
        }
    }

    // MARK: Last time

    private var storageName: String { "calculator.\(calculator.rawValue)" }

    func save(to defaults: UserDefaults = .standard) {
        guard let data = try? JSONEncoder().encode(entries) else { return }
        defaults.set(data, forKey: storageName)
    }

    static func last(_ calculator: Calculator, in defaults: UserDefaults = .standard) -> Entries? {
        defaults.data(forKey: "calculator.\(calculator.rawValue)")
            .flatMap { try? JSONDecoder().decode(Entries.self, from: $0) }
    }
}
