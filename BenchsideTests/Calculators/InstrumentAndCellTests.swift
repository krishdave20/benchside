import Testing

@testable import Benchside

@Suite struct CentrifugeTests {
    /// omega = 13000 x 2 pi / 60 = 1361.357 rad/s. Squared x 0.084 m / 9.80665 = 15,874.6.
    /// The usual 1.118e-5 shortcut gives 15,871, which agrees to its four figures.
    @Test func speedToForce() throws {
        let done = try Centrifuge.force(speed: RotationalSpeed(13_000, .rpm), radius: Length(8.4, .centimeters))
        #expect(close(done.output, CentrifugalForce(15_874.6, .timesGravity), relative: 1e-5))
        #expect(close(done.output.value(in: .timesGravity), 1.118e-5 * 8.4 * 13_000 * 13_000, relative: 1e-3))
    }

    /// sqrt(5000 x 9.80665 / 0.1) = 700.2375 rad/s = 6686.8 rpm.
    @Test func forceToSpeed() throws {
        let done = try Centrifuge.speed(force: CentrifugalForce(5000, .timesGravity), radius: Length(100, .millimeters))
        #expect(close(done.output, RotationalSpeed(6686.8, .rpm), relative: 1e-5))
        let back = try Centrifuge.force(speed: done.output, radius: Length(10, .centimeters))
        #expect(close(back.output, CentrifugalForce(5000, .timesGravity)))
    }

    @Test(arguments: badNumbers) func refusesBadInput(value: Double) {
        let radius = Length(1, .centimeters)
        expectRejected(value, .speed) { _ = try Centrifuge.force(speed: RotationalSpeed(value, .rpm), radius: radius) }
        expectRejected(value, .force) { _ = try Centrifuge.speed(force: CentrifugalForce(value, .timesGravity), radius: radius) }
        expectRejected(value, .rotorRadius) { _ = try Centrifuge.force(speed: RotationalSpeed(1, .rpm), radius: Length(value, .meters)) }
    }
}

@Suite struct CultureTests {
    /// 0.4 x 7e8 = 2.8e8. Changing the factor to 8e8 gives 3.2e8.
    @Test func cellsFromOD() throws {
        let done = try CultureDensity.cells(at: OpticalDensity(0.4, .od600))
        #expect(close(done.output.estimatedValue, CellDensity(2.8e8, .perMilliliter)))
        #expect(done.output.basis == .opticalDensity)
        #expect(done.record.results.allSatisfy { $0.isEstimate })
        #expect(done.record.inputs.contains { $0.field == .cellsPerOD && $0.source != nil })

        let mine = ODCalibration(cellsAtODOne: CellDensity(8e8, .perMilliliter), source: "plate counts")
        #expect(try close(
            CultureDensity.cells(at: OpticalDensity(0.4, .od600), calibration: mine).output.estimatedValue,
            CellDensity(3.2e8, .perMilliliter)))
    }

    /// 50 mL x 0.05 / 2.5 = 1 mL.
    @Test func diluteToTargetOD() throws {
        let done = try CultureDensity.volume(
            of: OpticalDensity(2.5, .od600), toReach: OpticalDensity(0.05, .od600), in: Volume(50, .milliliters))
        #expect(close(done.output.estimatedValue.stockVolume, Volume(1, .milliliters)))
        #expect(close(done.output.estimatedValue.diluentVolume, Volume(49, .milliliters)))
        #expect(done.record.results.allSatisfy { $0.isEstimate })
        #expect(throws: CalculationError.targetExceedsStock) {
            try CultureDensity.volume(
                of: OpticalDensity(0.05, .od600), toReach: OpticalDensity(1, .od600), in: Volume(1, .milliliters))
        }
    }

    /// 0.1 to 0.8 is three doublings in 90 min: 30 min each. ln 8 / 1.5 h = 1.386294 per hour.
    @Test func doublingTime() throws {
        let done = try Growth.rate(
            from: OpticalDensity(0.1, .od600), to: OpticalDensity(0.8, .od600), over: TimeSpan(90, .minutes))
        #expect(close(done.output.estimatedValue.doublingTime, TimeSpan(30, .minutes)))
        #expect(close(done.output.estimatedValue.growthRate, GrowthRate(1.3862944, .perHour)))
    }

    @Test func noGrowthHasNoDoublingTime() {
        for second in [0.5, 0.2] {
            #expect(throws: CalculationError.noGrowth) {
                try Growth.rate(
                    from: OpticalDensity(0.5, .od600), to: OpticalDensity(second, .od600), over: TimeSpan(1, .hours))
            }
        }
    }

    @Test(arguments: badNumbers) func refusesBadInput(value: Double) {
        let one = OpticalDensity(1, .od600)
        let bad = OpticalDensity(value, .od600)
        expectRejected(value, .opticalDensity) { _ = try CultureDensity.cells(at: bad) }
        expectRejected(value, .firstReading) { _ = try Growth.rate(from: bad, to: one, over: TimeSpan(1, .hours)) }
        expectRejected(value, .secondReading) { _ = try Growth.rate(from: one, to: bad, over: TimeSpan(1, .hours)) }
        expectRejected(value, .elapsedTime) { _ = try Growth.rate(from: one, to: one, over: TimeSpan(value, .hours)) }
    }
}

@Suite struct CountingTests {
    /// 180 live over 4 squares is 45 per square. x 2 x 10^4 = 9e5 per mL. 180 of 200 is 90 percent.
    @Test func hemocytometer() throws {
        let out = try Hemocytometer.count(live: 180, dead: 20, squares: 4, dilution: DilutionFactor(2, .fold)).output
        #expect(close(out.liveCells, CellDensity(9e5, .perMilliliter)))
        #expect(close(out.totalCells, CellDensity(1e6, .perMilliliter)))
        #expect(close(out.viabilityPercent, 90))
    }

    @Test func zeroDeadIsFineButAnEmptyGridIsNot() throws {
        #expect(try Hemocytometer.count(live: 10, dead: 0, squares: 1, dilution: .none).output.viabilityPercent == 100)
        #expect(try Hemocytometer.count(live: 0, dead: 5, squares: 1, dilution: .none).output.viabilityPercent == 0)
        #expect(throws: CalculationError.notPositive(.cellsCounted)) {
            try Hemocytometer.count(live: 0, dead: 0, squares: 4, dilution: .none)
        }
        #expect(throws: CalculationError.negative(.deadCells)) {
            try Hemocytometer.count(live: 5, dead: -1, squares: 4, dilution: .none)
        }
        #expect(throws: CalculationError.notPositive(.squaresCounted)) {
            try Hemocytometer.count(live: 5, dead: 1, squares: 0, dilution: .none)
        }
    }

    /// 150 colonies x 10^5 / 0.1 mL = 1.5e8 per mL.
    @Test func colonies() throws {
        let done = try ColonyCount.density(
            colonies: 150, dilution: DilutionFactor(1e5, .fold), volumePlated: Volume(100, .microliters))
        #expect(close(done.output, ColonyDensity(1.5e8, .perMilliliter)))
    }

    /// 100 pg = 1e-4 ug. Plated share: 1/100 of the outgrowth after dilution, 30 of 300 uL. 150 / 1e-4 / 1e-3 = 1.5e9.
    @Test func transformationEfficiency() throws {
        let done = try TransformationEfficiency.calculate(
            colonies: 150, dna: Mass(100, .picograms), outgrowthVolume: Volume(300, .microliters),
            dilution: DilutionFactor(100, .fold), volumePlated: Volume(30, .microliters))
        #expect(close(done.output, ColoniesPerMass(1.5e9, .perMicrogram)))
        // 20 colonies, a tenth plated: 20 / 1e-4 / 0.1 = 2e6.
        let second = try TransformationEfficiency.calculate(
            colonies: 20, dna: Mass(100, .picograms), outgrowthVolume: Volume(1000, .microliters),
            dilution: .none, volumePlated: Volume(100, .microliters))
        #expect(close(second.output, ColoniesPerMass(2e6, .perMicrogram)))
    }

    @Test func refusesImpossibleCounts() {
        let volume = Volume(100, .microliters)
        #expect(throws: CalculationError.notPositive(.colonies)) {
            try ColonyCount.density(colonies: 0, dilution: .none, volumePlated: volume)
        }
        #expect(throws: CalculationError.dilutionFactorTooSmall) {
            // 10^-5 typed where 10^5 was meant.
            try ColonyCount.density(colonies: 10, dilution: DilutionFactor(1e-5, .fold), volumePlated: volume)
        }
        #expect(throws: CalculationError.partExceedsWhole(part: .volumePlated, whole: .outgrowthVolume)) {
            try TransformationEfficiency.calculate(
                colonies: 5, dna: Mass(1, .nanograms), outgrowthVolume: volume, dilution: .none,
                volumePlated: Volume(1, .milliliters))
        }
    }

    @Test(arguments: badNumbers) func refusesBadInput(value: Double) {
        expectRejected(value, .volumePlated) {
            _ = try ColonyCount.density(colonies: 5, dilution: .none, volumePlated: Volume(value, .liters))
        }
        expectRejected(value, .dnaMass) {
            _ = try TransformationEfficiency.calculate(
                colonies: 5, dna: Mass(value, .grams), outgrowthVolume: Volume(1, .liters), dilution: .none,
                volumePlated: Volume(1, .liters))
        }
    }
}

@Suite struct CellCultureTests {
    /// 2e4 x 9.5 = 1.9e5 cells per well. / 1.2e6 per mL = 158.333 uL. Six wells need 950 uL.
    @Test func seeding() throws {
        let out = try Seeding.plan(
            target: SurfaceDensity(2e4, .perSquareCentimeter), area: Area(9.5, .squareCentimeters),
            suspension: CellDensity(1.2e6, .perMilliliter), wells: 6, finalVolumePerWell: Volume(2, .milliliters)).output
        #expect(close(out.suspensionPerWell, Volume(158.33333, .microliters)))
        #expect(close(out.totalSuspension, Volume(950, .microliters)))
        #expect(close(out.mediumPerWell, Volume(1841.66667, .microliters)))
    }

    @Test func refusesASuspensionThatIsTooThin() {
        #expect(throws: CalculationError.partExceedsWhole(part: .suspensionVolume, whole: .finalVolume)) {
            try Seeding.plan(
                target: SurfaceDensity(1e5, .perSquareCentimeter), area: Area(10, .squareCentimeters),
                suspension: CellDensity(1e5, .perMilliliter), wells: 1, finalVolumePerWell: Volume(2, .milliliters))
        }
    }

    /// 1:4 of 8 mL is 2 mL, topped up with 10 mL to reach 12 mL.
    @Test func split() throws {
        let out = try SplitRatio.plan(
            suspension: Volume(8, .milliliters), ratio: DilutionFactor(4, .fold), newVesselVolume: Volume(12, .milliliters)).output
        #expect(close(out.stockVolume, Volume(2, .milliliters)))
        #expect(close(out.diluentVolume, Volume(10, .milliliters)))
        #expect(throws: CalculationError.partExceedsWhole(part: .suspensionVolume, whole: .finalVolume)) {
            try SplitRatio.plan(
                suspension: Volume(8, .milliliters), ratio: DilutionFactor(2, .fold), newVesselVolume: Volume(3, .milliliters))
        }
    }

    @Test(arguments: badNumbers) func refusesBadInput(value: Double) {
        expectRejected(value, .cellDensity) {
            _ = try Seeding.plan(
                target: SurfaceDensity(1, .perSquareCentimeter), area: Area(1, .squareCentimeters),
                suspension: CellDensity(value, .perMilliliter), wells: 1, finalVolumePerWell: Volume(2, .milliliters))
        }
        expectRejected(value, .suspensionVolume) {
            _ = try SplitRatio.plan(suspension: Volume(value, .liters), ratio: .none, newVesselVolume: Volume(1, .liters))
        }
    }
}
