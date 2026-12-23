/// Which calculators come first for what somebody does most.
extension Calculator {
    /// Most useful first, each one once, taking turns between the kinds of work.
    static func first(for work: Set<BenchWork>) -> [Calculator] {
        // A set has no order, so the order of the cases is used.
        let lists = BenchWork.allCases.filter(work.contains).map(\.calculators)
        var found: [Calculator] = []
        for place in 0..<(lists.map(\.count).max() ?? 0) {
            for list in lists where place < list.count && !found.contains(list[place]) { found.append(list[place]) }
        }
        return found
    }
}

extension Calculator.Group {
    /// The groups for that work first. All of them are always there.
    static func inOrder(for work: Set<BenchWork>) -> [Calculator.Group] {
        let first = Calculator.first(for: work).map(\.group)
        return allCases.filter(first.contains) + allCases.filter { !first.contains($0) }
    }
}

private extension BenchWork {
    var calculators: [Calculator] {
        switch self {
        case .pcr: [.primer, .dnaConcentration]
        case .cloning: [.ligation, .transformation]
        case .gels: [.gel, .dnaAmount]
        case .buffers: [.molarity, .dilution, .percentWeight]
        case .bacteria: [.opticalDensity, .antibiotic, .colonies]
        case .cellCulture: [.cellCount, .split, .seeding]
        case .proteins: [.dilution, .serialDilution]
        }
    }
}
