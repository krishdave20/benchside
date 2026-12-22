import Testing

@testable import Benchside

@Suite struct SerialDilutionTests {
    private func series(
        start: Double = 90, fold: Double = 3, count: Int = 4, volume: Double = 150,
        replicates: Int = 1, neatFirst: Bool = true, plate: PlateFormat = .wells96
    ) throws -> Calculation<SerialDilutionPlan<MolarConcentration>> {
        try SerialDilution.plan(
            start: MolarConcentration(start, .micromolar), factor: DilutionFactor(fold, .fold),
            wells: count, volumePerWell: Volume(volume, .microliters), replicates: replicates,
            firstWellIsUndiluted: neatFirst, plate: plate)
    }

    /// Threefold, 150 uL: move 50 uL into 100 uL. 90, 30, 10, 3.333 uM.
    @Test func threefold() throws {
        let plan = try series().output
        #expect(close(plan.transferVolume, Volume(50, .microliters)))
        #expect(close(plan.diluentVolume, Volume(100, .microliters)))
        let expected = [90, 30, 10, 10.0 / 3]
        #expect(plan.steps.count == 4)
        for (step, value) in zip(plan.steps, expected) {
            #expect(close(step.concentration, MolarConcentration(value, .micromolar)))
        }
        #expect(plan.steps.map(\.wells.first?.name) == ["A1", "A2", "A3", "A4"])
        // Neat well holds 150 uL. Three diluted wells take 100 uL each.
        #expect(close(plan.totalStock, Volume(150, .microliters)))
        #expect(close(plan.totalDiluent, Volume(300, .microliters)))
        #expect(close(plan.volumeLeftPerWell, Volume(100, .microliters)))
    }

    @Test func startingDiluted() throws {
        let plan = try series(neatFirst: false).output
        #expect(close(plan.steps[0].concentration, MolarConcentration(30, .micromolar)))
        #expect(close(plan.totalStock, Volume(50, .microliters)))
        #expect(close(plan.totalDiluent, Volume(400, .microliters)))
    }

    @Test func replicatesGoDownTheRows() throws {
        let plan = try series(replicates: 3).output
        #expect(plan.steps[1].wells.map(\.name) == ["A2", "B2", "C2"])
        #expect(close(plan.totalDiluent, Volume(900, .microliters)))
    }

    @Test func refusesASeriesThatDoesNotFit() {
        #expect(throws: CalculationError.doesNotFitPlate) { try series(count: 13) }
        #expect(throws: CalculationError.doesNotFitPlate) { try series(replicates: 9) }
        #expect(throws: CalculationError.doesNotFitPlate) { try series(count: 4, plate: .wells6) }
    }

    @Test func refusesAFactorThatDoesNotDilute() {
        #expect(throws: CalculationError.dilutionFactorTooSmall) { try series(fold: 1) }
        #expect(throws: CalculationError.dilutionFactorTooSmall) { try series(fold: 0.1) }
    }

    @Test(arguments: badNumbers) func refusesBadInput(value: Double) {
        expectRejected(value, .startConcentration) { _ = try series(start: value) }
        expectRejected(value, .dilutionFactor) { _ = try series(fold: value) }
        expectRejected(value, .volumePerWell) { _ = try series(volume: value) }
    }

    @Test func refusesNoWells() {
        #expect(throws: CalculationError.notPositive(.wellCount)) { try series(count: 0) }
        #expect(throws: CalculationError.notPositive(.replicates)) { try series(replicates: -1) }
    }

    @Test func plateShapes() {
        for format in PlateFormat.allCases {
            #expect(format.rows * format.columns == format.rawValue)
        }
        #expect(Well(row: 7, column: 11).name == "H12")
        #expect(Well(row: 15, column: 23).name == "P24")
    }
}

@Suite struct MasterMixTests {
    let parts = [
        MixComponent(name: "2X mix", volumePerReaction: Volume(12.5, .microliters)),
        MixComponent(name: "forward primer", volumePerReaction: Volume(1.25, .microliters)),
        MixComponent(name: "reverse primer", volumePerReaction: Volume(1.25, .microliters)),
        MixComponent(name: "water", volumePerReaction: Volume(9, .microliters)),
        MixComponent(name: "template", volumePerReaction: Volume(1, .microliters), isAddedPerTube: true),
    ]

    /// 10 reactions plus 10 percent is 11 portions. Template stays out of the mix.
    @Test func percentOverage() throws {
        let plan = try MasterMix.plan(components: parts, reactions: 10, overage: .percent(10)).output
        #expect(plan.totals.map(\.name) == ["2X mix", "forward primer", "reverse primer", "water"])
        for (total, expected) in zip(plan.totals, [137.5, 13.75, 13.75, 99]) {
            #expect(close(total.volume, Volume(expected, .microliters)))
        }
        #expect(close(plan.mixPerTube, Volume(24, .microliters)))
        #expect(close(plan.totalMix, Volume(264, .microliters)))
    }

    /// 24 uL shared per tube. 8 x 24 + 20 = 212 uL, so each part scales by 212 / 24.
    @Test func deadVolume() throws {
        let plan = try MasterMix.plan(
            components: parts, reactions: 8, overage: .deadVolume(Volume(20, .microliters))).output
        #expect(close(plan.totalMix, Volume(212, .microliters)))
        for (total, expected) in zip(plan.totals, [12.5, 1.25, 1.25, 9]) {
            #expect(close(total.volume, Volume(expected * 212 / 24, .microliters)))
        }
    }

    @Test func extraReactionsAndNoExtra() throws {
        let two = try MasterMix.plan(components: parts, reactions: 8, overage: .extraReactions(2)).output
        #expect(close(two.totalMix, Volume(240, .microliters)))
        let none = try MasterMix.plan(components: parts, reactions: 8, overage: .percent(0)).output
        #expect(close(none.totalMix, Volume(192, .microliters)))
    }

    @Test func warnsAboutThePerTubeAddition() throws {
        let tiny = parts.dropLast() + [
            MixComponent(name: "template", volumePerReaction: Volume(0.2, .microliters), isAddedPerTube: true)
        ]
        let warnings = try MasterMix.plan(components: Array(tiny), reactions: 8, overage: .percent(10)).record.warnings
        guard case .smallVolume(_, let name, _, _)? = warnings.first else {
            Issue.record("expected a warning")
            return
        }
        #expect(warnings.count == 1 && name == "template")
    }

    @Test func refusesImpossibleMixes() {
        #expect(throws: CalculationError.emptyList(.components)) {
            try MasterMix.plan(components: [parts[4]], reactions: 1, overage: .percent(0))
        }
        #expect(throws: CalculationError.notPositive(.reactions)) {
            try MasterMix.plan(components: parts, reactions: 0, overage: .percent(0))
        }
        for overage: MasterMix.Overage in [.percent(-1), .extraReactions(-1), .deadVolume(Volume(-1, .microliters))] {
            #expect(throws: CalculationError.negative(.overage)) {
                try MasterMix.plan(components: parts, reactions: 1, overage: overage)
            }
        }
        #expect(throws: CalculationError.notFinite(.overage)) {
            try MasterMix.plan(components: parts, reactions: 1, overage: .percent(.nan))
        }
    }

    @Test(arguments: badNumbers) func refusesBadInput(value: Double) {
        expectRejected(value, .componentVolume) {
            let bad = MixComponent(name: "x", volumePerReaction: Volume(value, .microliters))
            _ = try MasterMix.plan(components: [bad], reactions: 1, overage: .percent(0))
        }
    }
}

@Suite struct RecipeScalerTests {
    /// 350 mL is 0.35 of a litre.
    @Test func scalesMassesAndVolumes() throws {
        let done = try RecipeScaler.scale(
            [
                RecipeItem(name: "tryptone", amount: .mass(Mass(10, .grams))),
                RecipeItem(name: "yeast extract", amount: .mass(Mass(5, .grams))),
                RecipeItem(name: "stock", amount: .volume(Volume(20, .milliliters))),
            ],
            from: Volume(1, .liters), to: Volume(350, .milliliters))
        let expected: [RecipeItem.Amount] = [
            .mass(Mass(3.5, .grams)), .mass(Mass(1.75, .grams)), .volume(Volume(7, .milliliters)),
        ]
        for (item, want) in zip(done.output, expected) {
            switch (item.amount, want) {
            case (.mass(let a), .mass(let b)): #expect(close(a, b))
            case (.volume(let a), .volume(let b)): #expect(close(a, b))
            default: Issue.record("the kind of amount changed")
            }
        }
    }

    @Test func refusesPartsBiggerThanTheWhole() {
        #expect(throws: CalculationError.partExceedsWhole(part: .components, whole: .recipeVolume)) {
            try RecipeScaler.scale(
                [RecipeItem(name: "x", amount: .volume(Volume(2, .liters)))],
                from: Volume(1, .liters), to: Volume(1, .liters))
        }
        #expect(throws: CalculationError.emptyList(.components)) {
            try RecipeScaler.scale([], from: Volume(1, .liters), to: Volume(1, .liters))
        }
    }

    @Test(arguments: badNumbers) func refusesBadInput(value: Double) {
        let item = RecipeItem(name: "x", amount: .mass(Mass(1, .grams)))
        let liter = Volume(1, .liters)
        expectRejected(value, .recipeVolume) {
            _ = try RecipeScaler.scale([item], from: Volume(value, .liters), to: liter)
        }
        expectRejected(value, .finalVolume) {
            _ = try RecipeScaler.scale([item], from: liter, to: Volume(value, .liters))
        }
        expectRejected(value, .componentMass) {
            let bad = RecipeItem(name: "x", amount: .mass(Mass(value, .grams)))
            _ = try RecipeScaler.scale([bad], from: liter, to: liter)
        }
    }
}
