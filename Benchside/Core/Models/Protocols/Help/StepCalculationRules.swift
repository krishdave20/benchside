import Foundation

/// The words that call for a calculation, one rule for each calculator.
struct StepCalculationRules {
    let sentence: String
    /// Looked at before any pattern. A pattern is slow to start, and most sentences need none.
    private let lower: String

    init(sentence: String) {
        self.sentence = sentence
        lower = sentence.lowercased()
    }

    private var amounts: StepAmounts { StepAmounts(text: sentence) }

    var matches: [StepCalculation] {
        let rules: [(words: [String], read: () -> StepCalculation?)] = [
            (["master", "reaction", "set up"], { masterMix }), (["agarose"], { gel }),
            (["dilut"], { serialDilution }), (["dilut", "antibod", "final", "induce", "stock"], { dilution }),
            (["antibiotic"], { antibiotic }), (["make", "prepare", "weigh", "dissolve", "example"], { molarity }),
            (["w/v", "v/v"], { percent }), (["ligation", "vector"], { ligation }), (["digest"], { digest }),
            (["a260", "concentration"], { dnaConcentration }), (["a280"], { protein }), (["primer", "oligo"], { primer }),
            (["efficiency"], { transformation }), ([" od"], { targetOpticalDensity }), ([" od", "doubling", "growth rate"], { growth }),
            (["count", "trypan"], { cellCount }), (["count"], { colonies }), (["split"], { split }), (["seed", "plate"], { seeding }),
            (["g", "rpm"], { spin }),
        ]
        let asked = rules.filter { $0.words.contains(where: lower.contains) }
        guard !asked.isEmpty else { return [] }
        // "Do not dilute" and "no need to count" call for nothing.
        let refusals = ["not", "don't", "never", "no need", "instead of"]
        if refusals.contains(where: lower.contains), says(/\b(?:do\s+not|don't|never|no\s+need|not\s+needed|instead\s+of)\b/) { return [] }
        return asked.compactMap { $0.read() }
    }

    private func says(_ pattern: Regex<Substring>) -> Bool { sentence.contains(pattern.ignoresCase()) }

    // MARK: Solutions

    private var dilution: StepCalculation? {
        guard serialDilution == nil, !says(/\bsplit\b|\bfreezing\b/) else { return nil }
        // "The diluted sample" has been diluted.
        let isAsked = says(/\bdilut(?:e|ing)\b|\bdiluted\s+1\s*:/)
        let ratio = ratio(in: /1\s*:\s*(\d[\d,]*)/)
        if isAsked || says(/\bantibod(?:y|ies)\b|\bdatasheet\s+dilution\b/), ratio.isThere {
            return StepCalculation(tool: .dilution, known: ratio.value.map(Self.strength) ?? [:])
        }
        if let (field, value) = target, isAsked { return StepCalculation(tool: .dilution, known: [field: value]) }
        let concentrations = amounts.has(MolarConcentration.self) || amounts.has(MassConcentration.self) || amounts.has(FoldConcentration.self)
        guard concentrations else { return nil }
        // "Dilute to 0, 0.5 and 1 mg/mL": there is something to work out, and no one number to start from.
        if isAsked, says(/\bdilut(?:e|ing)\b.*\bto\b.*\d/) { return StepCalculation(tool: .dilution) }
        if says(/\bfinal\)|\bfinal\s+concentration\s+of\b|\binduce\s+with\b|\d\s*(?:[mnµ]?M|[mnµ]g\/[mµ]L|[X×])\s+stock\b/) {
            return StepCalculation(tool: .dilution, known: final.map { [$0.0: $0.1] } ?? [:])
        }
        return nil
    }

    /// 1:100 is one part in a hundred, which is also what makes a 100X stock 1X. With small ones, people differ on
    /// whether 1:4 is four parts or five, so those are left for the person.
    private static func strength(_ ratio: Double) -> [Field: RecordedValue] {
        guard ratio >= 50 else { return [:] }
        return [
            .stockConcentration: FoldConcentration(ratio, .fold).recorded, .targetConcentration: FoldConcentration(1, .fold).recorded,
        ]
    }

    /// "Dilute it to 10 mM."
    private var target: (Field, RecordedValue)? { concentration(after: /\bto\s+(?:about\s+|a\s+final\s+)?$/) }
    private var final: (Field, RecordedValue)? { concentration(after: /\b(?:final\s+concentration\s+of|induce\s+with)\s+$/) }

    private func concentration(after words: Regex<Substring>) -> (Field, RecordedValue)? {
        let found = [
            amounts.amount(MolarConcentration.self, after: words)?.recorded, amounts.amount(MassConcentration.self, after: words)?.recorded,
            amounts.amount(FoldConcentration.self, after: words)?.recorded,
        ].compactMap(\.self)
        return found.count == 1 ? (.targetConcentration, found[0]) : nil
    }

    private var antibiotic: StepCalculation? {
        says(/\badd\s+(?:the\s+|an?\s+|any\s+|your\s+)?antibiotics?\b/) ? StepCalculation(tool: .antibiotic) : nil
    }

    private var molarity: StepCalculation? {
        let volumeOf = says(/\d\s*(?:mL|L|µL)\s+of\s+(?:an?\s+)?\d+(?:\.\d+)?\s*[mµn]?M\b/)
        let isMade = says(/\b(?:make|prepare|weigh|dissolve|example\s+for)\b/) && !says(/\bstock\s+plus\b|\bdilut/)
        let isWeighed = says(/\bstock\s+solution\b.*\bweigh|\bweigh\w*\b.*\b(?:stock\s+solution|for\s+an?\s+\d+(?:\.\d+)?\s*[mµn]?M)\b/)
        guard volumeOf && isMade || isWeighed else { return nil }
        var known: [Field: RecordedValue] = [:]
        known[.concentration] = amounts.only(MolarConcentration.self)?.recorded
        if volumeOf { known[.volume] = amounts.only(Volume.self)?.recorded }
        return StepCalculation(tool: .molarity, known: known)
    }

    /// Only where the step says which kind of percent it is.
    private var percent: StepCalculation? {
        guard says(/\b(?:make|prepare|weigh|dissolve)\b/) else { return nil }
        if says(/%\s*\(?w\/v/) {
            return StepCalculation(tool: .percentWeight, known: known(.percent, amounts.only(PercentWeightVolume.self)))
        }
        guard says(/%\s*\(?v\/v/) else { return nil }
        return StepCalculation(tool: .percentVolume, known: known(.percent, amounts.only(PercentVolumeVolume.self)))
    }

    private var serialDilution: StepCalculation? {
        guard says(/\bserial(?:ly)?\s+dilut|\bdilution\s+series\b|\d-?\s*fold\s+dilution|\bdilute\s+down\s+the\s+series\b/) else { return nil }
        var known: [Field: RecordedValue] = [:]
        let folds = sentence.matches(of: /(\d+(?:\.\d+)?)\s*-?\s*fold\b/.ignoresCase())
        if folds.count == 1, StepAmounts.isAlone(folds[0].range, in: sentence), let fold = Double(folds[0].1), fold > 1 {
            known[.dilutionFactor] = DilutionFactor(fold, .fold).recorded
        }
        if let points = sentence.firstMatch(of: /\b(\d{1,2})-point\b/.ignoresCase()), let count = Int(points.1) { known[.wellCount] = .count(count) }
        return StepCalculation(tool: .serialDilution, known: known)
    }

    private var masterMix: StepCalculation? {
        // "2× master mix" is a bottle, not a mix to work out.
        let isMade = says(/\b(?:make|prepare|assemble|set\s+up)\b[^,;]*\bmaster\s*mix\b/) && !says(/\d\s*[X×]\s+(?:\w+\s+)?master\s*mix/)
        let isReaction = says(/\d\s*[µu]L\s+(?:PCR\s+|qPCR\s+)?reactions?\b/) || says(/^set\s+up\s+(?:the\s+)?(?:reactions|q?PCRs?)$/)
        return isMade || isReaction ? StepCalculation(tool: .masterMix) : nil
    }

    // MARK: DNA and protein

    private var gel: StepCalculation? {
        guard says(/%\s*(?:\(?w\/v\)?\s*)?agarose\b|\bweigh\s+(?:the\s+|out\s+)?agarose\b/) else { return nil }
        return StepCalculation(tool: .gel, known: known(.percent, amounts.only(PercentWeightVolume.self)))
    }

    private var ligation: StepCalculation? {
        guard says(/\binsert\s*:\s*vector\b|\bset\s+up\s+(?:the\s+|a\s+)?(?:\d+\s*[µu]L\s+)?ligations?\b/) else { return nil }
        var known: [Field: RecordedValue] = [:]
        let ratios = sentence.matches(of: /(\d{1,2})\s*:\s*1\s+(?:molar\s+ratio\s+of\s+)?insert\s*:\s*vector\b/.ignoresCase())
        if ratios.count == 1, StepAmounts.isAlone(ratios[0].range, in: sentence), let ratio = Double(ratios[0].1) { known[.molarRatio] = .ratio(ratio) }
        return StepCalculation(tool: .ligation, known: known)
    }

    private var digest: StepCalculation? {
        guard says(/\bdigest\s+(?:about\s+)?\d+(?:\.\d+)?\s*[µun]g\b/) else { return nil }
        var known = known(.dnaMass, amounts.only(Mass.self))
        known[.totalVolume] = amounts.amount(Volume.self, after: /\bin\s+(?:a\s+total\s+of\s+)?$/)?.recorded
        return StepCalculation(tool: .digest, known: known)
    }

    private var dnaConcentration: StepCalculation? {
        says(/\bA260\b|\bmeasure\s+(?:the\s+)?(?:DNA|RNA)\s+concentration\b/) ? StepCalculation(tool: .dnaConcentration) : nil
    }

    private var protein: StepCalculation? {
        says(/\bprotein\s+concentration\b.*\bA280\b|\bA280\b.*\bprotein\s+concentration\b/) ? StepCalculation(tool: .protein) : nil
    }

    private var primer: StepCalculation? {
        guard says(/\bresuspend\s+(?:the\s+|each\s+|your\s+|dry\s+)*(?:primers?|oligos?)\b/) else { return nil }
        return StepCalculation(tool: .primer, known: known(.targetConcentration, amounts.only(MolarConcentration.self)))
    }

    private var transformation: StepCalculation? {
        says(/\btransformation\s+efficiency\b/) ? StepCalculation(tool: .transformation) : nil
    }

    // MARK: Cultures and cells

    private var targetOpticalDensity: StepCalculation? {
        let pattern = /\b(?:dilute|resuspend|adjust|bring)\b.*?\bto\s+(?:an?\s+)?OD(?:600)?\s+(?:of\s+)?(?:about\s+)?(\d+(?:\.\d+)?)/
        guard let match = sentence.firstMatch(of: pattern.ignoresCase()) else { return nil }
        let number = match.1.startIndex..<match.1.endIndex
        let target = StepAmounts.isAlone(number, in: sentence) ? Double(match.1).map { OpticalDensity($0, .od600) } : nil
        return StepCalculation(tool: .targetOpticalDensity, known: known(.targetOpticalDensity, target))
    }

    private var growth: StepCalculation? {
        says(/\b(?:doubling\s+time|growth\s+rate)\b|\b(?:read|measure)\s+(?:the\s+)?OD(?:600)?\s+(?:over\s+time|every)\b/)
            ? StepCalculation(tool: .growth) : nil
    }

    private var cellCount: StepCalculation? {
        let mixesDye = says(/\btrypan\s+blue\b/)
        let counts = says(/\bcount\b(?:(?!plates|colon|[.;]).){0,60}\bcells\b|\bcount\b.*\bhemocytometer\b|\bcount\s+and\s+check\s+viability\b|\bfor\s+a\s+(?:cell\s+)?count\b/)
        // "Count cells touching the top line" is how to do it, and still that calculation.
        guard mixesDye || counts else { return nil }
        var known: [Field: RecordedValue] = [:]
        if says(/\b1\s*:\s*1\s+(?:with|in)\s+(?:0\.4%\s+)?trypan\s+blue\b/) { known[.dilutionFactor] = DilutionFactor(2, .fold).recorded }
        if says(/\b(?:four|4)\s+(?:large\s+)?corner\s+squares\b/) { known[.squaresCounted] = .count(4) }
        return StepCalculation(tool: .cellCount, known: known)
    }

    private var colonies: StepCalculation? {
        says(/\bcount\s+(?:the\s+|your\s+)?(?:colonies|plates)\b/) ? StepCalculation(tool: .colonies) : nil
    }

    private var split: StepCalculation? {
        guard says(/\bat\s+(?:the\s+|a\s+)?split\s+ratio\b|\bsplit\s+(?:the\s+)?(?:cells?|cultures?|flasks?)\b|\bsplit\s+(?:at\s+)?1\s*:\s*\d/) else { return nil }
        let ratio = ratio(in: /1\s*:\s*(\d[\d,]*)/).value.map { DilutionFactor($0, .fold) }
        return StepCalculation(tool: .split, known: known(.splitRatio, ratio))
    }

    private var seeding: StepCalculation? {
        let isSeeded = says(/\bseed\s+(?:the\s+|new\s+|your\s+)?(?:cells|plates?|wells|flasks|dishes|\d)/)
        // Bacteria are plated too, and are not counted per square centimeter.
        guard isSeeded || says(/\bplate\s+(?:the\s+)?cells\b.*\bconfluen/) else { return nil }
        let perWell = says(/\d\s*[mµu]L\s+(?:per|in\s+each)\s+well\b/) ? amounts.only(Volume.self) : nil
        return StepCalculation(tool: .seeding, known: known(.finalVolume, perWell))
    }

    // MARK: Spins

    private var spin: StepCalculation? {
        guard sentence.contains(where: \.isNumber), lower.contains("rpm") || sentence.contains("×") || lower.contains("x g") || lower.contains("xg")
        else { return nil }
        let forces = sentence.matches(of: /(\d[\d,]*)\s*[x×]\s*g\b/)
        if !forces.isEmpty {
            // "5 × g" is a line of math and no spin.
            guard let first = Self.whole(forces[0].1), first >= 10 else { return nil }
            let isOne = forces.count == 1 && StepAmounts.isAlone(forces[0].range, in: sentence)
            return StepCalculation(tool: .speed, known: isOne ? [.force: CentrifugalForce(first, .timesGravity).recorded] : [:])
        }
        // A shaker turns too.
        guard says(/\b(?:spin|centrifuge|pellet)\b/), !says(/\b(?:shak|rock|stir|rotat|swirl)\w*/) else { return nil }
        let speeds = sentence.matches(of: /(\d[\d,]*)\s*rpm\b/.ignoresCase())
        guard let first = speeds.first.flatMap({ Self.whole($0.1) }) else { return nil }
        let isOne = speeds.count == 1 && StepAmounts.isAlone(speeds[0].range, in: sentence)
        return StepCalculation(tool: .force, known: isOne ? [.speed: RotationalSpeed(first, .rpm).recorded] : [:])
    }

    // MARK: Numbers

    /// "12,000" is twelve thousand here. Nobody spins at 12.
    private static func whole(_ digits: Substring) -> Double? {
        let number = StepReader.Number(digits, groupsAreClear: true)
        return number.isClear ? number.readings.first : nil
    }

    /// The N of the only 1:N in the sentence.
    private func ratio(in pattern: Regex<(Substring, Substring)>) -> (isThere: Bool, value: Double?) {
        let found = sentence.matches(of: pattern).filter { Self.whole($0.1).map { $0 > 1 } ?? false }
        guard found.count == 1, StepAmounts.isAlone(found[0].range, in: sentence) else { return (!found.isEmpty, nil) }
        return (true, Self.whole(found[0].1))
    }

    private func known(_ field: Field, _ value: (some Quantity)?) -> [Field: RecordedValue] { value.map { [field: $0.recorded] } ?? [:] }
}
