/// The calculators that can be filled in by touch.
enum Calculator: String, CaseIterable, Identifiable, Hashable {
    case dilution, antibiotic, molarity, percentWeight, percentVolume, serialDilution, recipe
    case gel, dnaConcentration, dnaAmount, protein
    case digest, ligation, transformation, primer, primerTools
    case opticalDensity, targetOpticalDensity, growth, colonies
    case cellCount, split, seeding
    case force, speed

    enum Group: String, CaseIterable, Identifiable {
        case solutions, dna, cloning, cultures, cells, spins
        var id: String { rawValue }
        var members: [Calculator] { Calculator.allCases.filter { $0.group == self } }

        var symbol: String {
            switch self {
            case .solutions: "drop.fill"
            case .dna: "rectangle.split.3x1.fill"
            case .cloning: "scissors"
            case .cultures: "chart.line.uptrend.xyaxis"
            case .cells: "circle.grid.2x2.fill"
            case .spins: "arrow.triangle.2.circlepath"
            }
        }
    }

    var id: String { rawValue }

    /// Shown on the Bench tab. The rest are one tap further.
    static let common: [Calculator] = [.dilution, .antibiotic, .molarity, .gel, .serialDilution, .force]

    var group: Group {
        switch self {
        case .dilution, .antibiotic, .molarity, .percentWeight, .percentVolume, .serialDilution, .recipe: .solutions
        case .gel, .dnaConcentration, .dnaAmount, .protein: .dna
        case .digest, .ligation, .transformation, .primer, .primerTools: .cloning
        case .opticalDensity, .targetOpticalDensity, .growth, .colonies: .cultures
        case .cellCount, .split, .seeding: .cells
        case .force, .speed: .spins
        }
    }

    var symbol: String {
        switch self {
        case .dilution: "drop.fill"
        case .antibiotic: "pills.fill"
        case .molarity: "scalemass.fill"
        case .percentWeight, .percentVolume: "percent"
        case .serialDilution: "square.grid.3x3.fill"
        case .gel: "rectangle.split.3x1.fill"
        case .recipe: "list.bullet.rectangle"
        case .protein: "waveform.path"
        case .digest: "scissors"
        case .primerTools: "character.magnify"
        case .ligation: "link"
        case .primer: "arrow.right.to.line"
        case .dnaConcentration: "waveform.path.ecg"
        case .dnaAmount: "number"
        case .transformation: "bolt.fill"
        case .opticalDensity: "eye.fill"
        case .targetOpticalDensity: "scope"
        case .growth: "chart.line.uptrend.xyaxis"
        case .colonies: "circle.grid.3x3.fill"
        case .cellCount: "squareshape.split.3x3"
        case .split: "arrow.triangle.branch"
        case .seeding: "circle.grid.2x2.fill"
        case .force, .speed: "arrow.triangle.2.circlepath"
        }
    }
}

/// One line of a form.
struct FormLine: Identifiable, Sendable {
    enum Entry: Sendable {
        case number([UnitChoice])
        case count
        case ratio
        /// Bases, written 5′ to 3′.
        case sequence
        case choice(FormChoice)
    }

    let field: Field
    let entry: Entry
    /// Empty is fine. The calculation then uses the value shown as the placeholder.
    var usual: String?
    /// Used where the plain field name could be misread, such as a volume that is per well.
    var label: String?

    var id: Field { field }
    var isOptional: Bool { usual != nil }

    var units: [UnitChoice] {
        if case .number(let units) = entry { units } else { [] }
    }
}

/// A menu in a form.
enum FormChoice: String, Sendable {
    case antibiotic, reagent, molecule
}
