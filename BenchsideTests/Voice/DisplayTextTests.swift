import Foundation
import Testing

@testable import Benchside

@Suite struct QuantityTextTests {
    let text = QuantityText(locale: Locale(identifier: "en_US"))

    private func screen(_ value: RecordedValue, _ field: Field = .volume, _ precision: QuantityText.Precision = .input) -> String {
        text.screen(value, field: field, precision: precision).replacingOccurrences(of: "\u{00A0}", with: " ")
    }

    @Test func picksTheUnitPeopleWouldWrite() {
        #expect(screen(.volume(Volume(1000, .microliters))) == "1 mL")
        #expect(screen(.volume(Volume(0.5, .milliliters))) == "500 µL")
        #expect(screen(.volume(Volume(9.9, .milliliters))) == "9.9 mL")
        #expect(screen(.volume(Volume(0.5, .microliters))) == "0.5 µL")
        #expect(screen(.volume(Volume(50, .nanoliters))) == "50 nL")
        #expect(screen(.volume(Volume(0.2, .nanoliters))) == "0.2 nL")
        #expect(screen(.volume(Volume(0, .liters))) == "0 L")
        #expect(screen(.massConcentration(MassConcentration(50, .milligramsPerMilliliter))) == "50 mg/mL")
        #expect(screen(.massConcentration(MassConcentration(100, .microgramsPerMilliliter))) == "100 µg/mL")
        #expect(screen(.massConcentration(MassConcentration(100, .nanogramsPerMicroliter)), .dnaConcentration) == "100 ng/µL")
        #expect(screen(.molarConcentration(MolarConcentration(300, .micromolar))) == "300 µM")
        #expect(screen(.speed(RotationalSpeed(13000, .rpm))) == "13,000 rpm")
        #expect(screen(.temperature(Temperature(37, .celsius))) == "37 °C")
    }

    @Test func closedUpUnits() {
        #expect(screen(.foldConcentration(FoldConcentration(100, .fold))) == "100X")
        #expect(screen(.percentWeightVolume(PercentWeightVolume(1.5, .percent))) == "1.5% w/v")
        #expect(screen(.dilutionFactor(DilutionFactor(10, .fold))) == "10-fold")
        #expect(screen(.dilutionFactor(DilutionFactor(4, .fold)), .splitRatio) == "1:4")
        #expect(screen(.percent(92)) == "92%")
    }

    @Test func resultsAreRoundedAndInputsAreNot() {
        let volume = RecordedValue.volume(Volume(12.34567, .microliters))
        #expect(screen(volume, .volume, .result) == "12.35 µL")
        #expect(screen(volume, .volume, .input) == "12.3457 µL")
    }

    @Test func largeCounts() {
        #expect(screen(.cellDensity(CellDensity(8e8, .perMilliliter))) == "8 × 10⁸ cells/mL")
        #expect(screen(.cellDensity(CellDensity(9.99999999e8, .perMilliliter))) == "1 × 10⁹ cells/mL")
        #expect(text.spoken(.cellDensity(CellDensity(8e8, .perMilliliter)), field: .cellDensity)
            == "800,000,000 cells per milliliter")
    }

    @Test func times() {
        #expect(screen(.time(TimeSpan(15, .seconds))) == "15 s")
        #expect(screen(.time(TimeSpan(90, .minutes))) == "1 h 30 min")
        #expect(screen(.time(TimeSpan(10, .minutes))) == "10 min")
        #expect(screen(.time(TimeSpan(90, .seconds))) == "1 min 30 s")
    }

    @Test func speechUsesFullNames() {
        #expect(text.spoken(.volume(Volume(1, .microliters)), field: .volume) == "1 microliter")
        #expect(text.spoken(.volume(Volume(50, .microliters)), field: .volume) == "50 microliters")
        #expect(text.spoken(.massConcentration(MassConcentration(100, .microgramsPerMilliliter)), field: .volume)
            == "100 micrograms per milliliter")
        #expect(text.spoken(.temperature(Temperature(37, .celsius)), field: .volume) == "37 degrees Celsius")
        #expect(text.spoken(.dilutionFactor(DilutionFactor(4, .fold)), field: .splitRatio) == "1 to 4")
    }

    @Test func everyUnitHasASpokenName() {
        func check<Q: Quantity>(_: Q.Type) {
            for unit in Q.Unit.allCases {
                #expect(Copy.lookup("unit.\(unit.rawValue).one") != nil, "\(unit.rawValue)")
                #expect(Copy.lookup("unit.\(unit.rawValue).other") != nil, "\(unit.rawValue)")
            }
        }
        check(Volume.self); check(Mass.self); check(Amount.self); check(TimeSpan.self); check(Length.self)
        check(Area.self); check(MassConcentration.self); check(MolarConcentration.self); check(FoldConcentration.self)
        check(PercentWeightVolume.self); check(PercentVolumeVolume.self); check(OpticalDensity.self)
        check(CellDensity.self); check(ActivityConcentration.self); check(RotationalSpeed.self)
        check(CentrifugalForce.self); check(MolarMass.self); check(Temperature.self); check(Absorbance.self)
        check(MassExtinction.self); check(SequenceLength.self); check(EnzymeActivity.self); check(SurfaceDensity.self)
        check(ColonyDensity.self); check(ColoniesPerMass.self); check(GrowthRate.self); check(DilutionFactor.self)
    }
}

@Suite struct CopyTests {
    static let volume = Volume(50, .microliters)
    static let errors: [CalculationError] = [
        .notFinite(.volume), .notPositive(.volume), .negative(.volume), .emptyList(.components), .targetExceedsStock,
        .partExceedsWhole(part: .stockVolume, whole: .finalVolume), .overOneHundredPercent, .dilutionFactorTooSmall,
        .doesNotFitPlate, .noGrowth, .chooseForm(reagent: "Tris", options: ["base", "HCl"]),
        .noMolecularWeight(reagent: "Tris"), .noPreset(reagent: "Tris"), .invalidBase("Z", position: 3), .sequenceTooShort,
    ]
    static let issues: [ParseIssue] = [
        .reworded,
        .ambiguousUnit(spoken: "mikes", candidates: [.volume(volume), .mass(Mass(50, .micrograms))]),
        .possibleMishearing(heard: "can", meant: "kanamycin"), .unusedNumber("12"), .missingUnit(12),
        .severalReagents(["amp", "kan"]), .mismatchedUnits, .missingDuration, .missingTime, .missingCycles,
        .implausibleTemperature(Temperature(950, .celsius)), .repeatedWord("next"),
        .assumedUnit(spoken: "mikes", .volume(volume)), .assumedNumber(150), .assumedDilution(DilutionFactor(100, .fold)),
        .assumedStage, .assumedTimer, .assumedProtocol, .assumedCorrection, .ambiguousTime, .unknownWords(["purple"]),
    ]

    /// A missing entry shows its own name on screen, such as "field.volume".
    private func isKey(_ text: String) -> Bool {
        text.wholeMatch(of: /[a-z]+\.[A-Za-z0-9.]+/) != nil || text.contains("%")
    }

    @Test func everyNameHasText() {
        let text = CalculationText()
        for field in Field.allCases { #expect(!isKey(text.name(field)), "\(field)") }
        for kind in CalculationKind.allCases { #expect(!isKey(text.title(kind, reagent: nil)), "\(kind)") }
        for problem in ListenProblem.allCases { #expect(Copy.lookup("problem.\(problem.rawValue)") != nil) }
        for command in RunCommand.allCases { #expect(Copy.lookup("command.\(command.rawValue)") != nil) }
    }

    @Test(arguments: errors) func errorsHaveText(error: CalculationError) {
        let text = CalculationText().error(error)
        #expect(!isKey(text.replacingOccurrences(of: "100%", with: "")), "\(text)")
    }

    @Test(arguments: issues) func issuesHaveText(issue: ParseIssue) {
        #expect(!isKey(IntentText().issue(issue)))
    }

    @Test func everyFieldTheParserAsksForHasAQuestion() throws {
        for fixture in ConversationTests.phrases {
            for missing in fixture.missing ?? [] where missing != "components" {
                #expect(Copy.lookup("ask.\(missing)") != nil, "\(missing)")
            }
        }
    }

    /// The rules in docs/COPY.md that a machine can check.
    @Test(arguments: [("Localizable", 300), ("Timers", 15), ("Calculators", 50), ("Stocks", 30), ("Sessions", 40), ("Settings", 50), ("Plain", 25), ("Notebook", 15), ("Protocols", 60), ("Locations", 40), ("Account", 40), ("MyWeek", 30), ("Reference", 40), ("Planning", 10), ("Calendars", 30), ("Backup", 40), ("Bench", 5), ("Tools", 40), ("Steps", 13), ("Steps", 15), ("Fun", 100), ("Paste", 50), ("Materials", 20)])
    func copyFollowsTheRules(table: String, atLeast: Int) throws {
        let url = try #require(Bundle.main.url(forResource: table, withExtension: "strings", subdirectory: "en.lproj")
            ?? Bundle.main.url(forResource: table, withExtension: "strings"))
        let strings = try #require(NSDictionary(contentsOf: url) as? [String: String])
        #expect(strings.count > atLeast)
        let banned = [
            "simply", "easily", "effortlessly", "smart", "unlock", "elevate", "journey", "dive in", "delve", "ensure",
            "comprehensive", "all-in-one", "powerful", "seamless", "revolutionary", "robust", "crucial", "leverage",
            "showcase", "underscore", "great job", "you're all set", "let's get started", "oops", "welcome", "i", "we", "key",
        ]
        let cheerful = [
            "idle.title.", "empty.", "listen.", "permission.title", "voice.more", "alert.finished.line.", "timers.new",
            "timers.done", "timers.holding", "calc.bench.title", "calc.waiting.", "handsFree.waiting",
            "handsFree.goAhead", "said.timer.line.", "protocol.empty.", "notebook.empty.", "notes.empty.", "wrap.done.line.",
            "stock.empty.", "pipette.empty.title", "mix.empty.", "mix.done.", "stock.shelf.line.", "welcome.", "calc.group.line.", "meet.",
            "voice.basicOnly.body", "place.empty.title", "about.name.body", "about.parents.body", "about.goodAt.body",
            "about.badAt.body", "about.dislikes.body", "settings.foot.", "news.settings.body", "news.yours", "week.empty.", "week.dump.prompt", "week.catchUp.title", "reference.idle.", "plate.empty.", "plate.done.",
            "fun.bingo.won", "fun.game.balanced", "fun.game.done",
        ]
        for (key, text) in strings {
            for character in ["—", "–", "“", "”", "’"] {
                #expect(!text.contains(character), "\(key): \(text)")
            }
            // Friendly lines may be as loud as the website. Errors, questions and numbers stay plain.
            if !cheerful.contains(where: { key.hasPrefix($0) }) {
                #expect(!text.contains("!") && !text.contains("..."), "\(key): \(text)")
            }
            #expect(!text.unicodeScalars.contains { $0.properties.isEmojiPresentation }, "\(key): \(text)")
            // "where was I" is something the person says, not the app.
            guard !key.hasPrefix("command.") else { continue }
            let words = " " + text.lowercased().split { !$0.isLetter && $0 != "'" && $0 != "-" }.joined(separator: " ") + " "
            // The app never says "I". Erlen does, in his own bubble.
            for word in banned where !(word == "i" && key.hasPrefix("meet.")) { #expect(!words.contains(" \(word) "), "\(key): \(text)") }
        }
    }
}
