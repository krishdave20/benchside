/// Mass, moles, volume and molar concentration: any one from the others.
/// In base units these are g, mol, L and mol/L, so no conversion factors appear below.
enum Molarity {
    static func mass(
        of form: WeighedForm, concentration: MolarConcentration, volume: Volume
    ) throws -> Calculation<Mass> {
        try Check.positive(form.molarMass, .molarMass)
        try Check.positive(concentration, .concentration)
        try Check.positive(volume, .volume)
        let mass = Mass(baseValue: concentration.baseValue * volume.baseValue * form.molarMass.baseValue)
        return try Calculation(
            .molarity, output: mass,
            inputs: [form.recorded, RecordedItem(.concentration, concentration), RecordedItem(.volume, volume)],
            formula: Formula.massFromMolarity, results: [RecordedItem(.mass, mass)])
    }

    static func concentration(
        of form: WeighedForm, mass: Mass, volume: Volume
    ) throws -> Calculation<MolarConcentration> {
        let moles = try amount(of: form, mass: mass).output
        try Check.positive(volume, .volume)
        let result = MolarConcentration(baseValue: moles.baseValue / volume.baseValue)
        return try Calculation(
            .molarity, output: result,
            inputs: [form.recorded, RecordedItem(.mass, mass), RecordedItem(.volume, volume)],
            formula: Formula.molarityFromMass, results: [RecordedItem(.concentration, result)])
    }

    static func volume(
        of form: WeighedForm, mass: Mass, concentration: MolarConcentration
    ) throws -> Calculation<Volume> {
        let moles = try amount(of: form, mass: mass).output
        try Check.positive(concentration, .concentration)
        let result = Volume(baseValue: moles.baseValue / concentration.baseValue)
        return try Calculation(
            .molarity, output: result,
            inputs: [form.recorded, RecordedItem(.mass, mass), RecordedItem(.concentration, concentration)],
            formula: Formula.volumeFromMass, results: [RecordedItem(.volume, result)])
    }

    static func amount(of form: WeighedForm, mass: Mass) throws -> Calculation<Amount> {
        try Check.positive(form.molarMass, .molarMass)
        try Check.positive(mass, .mass)
        let result = Amount(baseValue: mass.baseValue / form.molarMass.baseValue)
        return try Calculation(
            .molarity, output: result, inputs: [form.recorded, RecordedItem(.mass, mass)],
            formula: Formula.amountFromMass, results: [RecordedItem(.amount, result)])
    }

    static func mass(of form: WeighedForm, amount: Amount) throws -> Calculation<Mass> {
        try Check.positive(form.molarMass, .molarMass)
        try Check.positive(amount, .amount)
        let result = Mass(baseValue: amount.baseValue * form.molarMass.baseValue)
        return try Calculation(
            .molarity, output: result, inputs: [form.recorded, RecordedItem(.amount, amount)],
            formula: Formula.massFromAmount, results: [RecordedItem(.mass, result)])
    }

    static func amount(concentration: MolarConcentration, volume: Volume) throws -> Calculation<Amount> {
        try Check.positive(concentration, .concentration)
        try Check.positive(volume, .volume)
        let result = Amount(baseValue: concentration.baseValue * volume.baseValue)
        return try Calculation(
            .molarity, output: result,
            inputs: [RecordedItem(.concentration, concentration), RecordedItem(.volume, volume)],
            formula: Formula.amountFromVolume, results: [RecordedItem(.amount, result)])
    }

    static func concentration(amount: Amount, volume: Volume) throws -> Calculation<MolarConcentration> {
        try Check.positive(amount, .amount)
        try Check.positive(volume, .volume)
        let result = MolarConcentration(baseValue: amount.baseValue / volume.baseValue)
        return try Calculation(
            .molarity, output: result,
            inputs: [RecordedItem(.amount, amount), RecordedItem(.volume, volume)],
            formula: Formula.concentrationFromAmount, results: [RecordedItem(.concentration, result)])
    }

    static func volume(amount: Amount, concentration: MolarConcentration) throws -> Calculation<Volume> {
        try Check.positive(amount, .amount)
        try Check.positive(concentration, .concentration)
        let result = Volume(baseValue: amount.baseValue / concentration.baseValue)
        return try Calculation(
            .molarity, output: result,
            inputs: [RecordedItem(.amount, amount), RecordedItem(.concentration, concentration)],
            formula: Formula.volumeFromAmount, results: [RecordedItem(.volume, result)])
    }
}
