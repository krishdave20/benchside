import Foundation
import Lexicon
import Testing

@testable import Benchside

struct StockTests {
    private let us = Locale(identifier: "en_US")
    private let lexicon: LabLexicon

    init() throws { lexicon = try LabLexicon.bundled() }

    private func stock(
        _ name: String, _ number: Double = 50, _ unit: LabelConcentration.Unit = .milligramsPerMilliliter, note: String? = nil
    ) throws -> Stock {
        Stock(name: name, concentration: try LabelConcentration(number, unit), note: note)
    }

    // MARK: Concentration

    @Test func theLabelTurnsIntoTheRightQuantity() throws {
        let micro = try LabelConcentration(5000, .microgramsPerMilliliter).value.quantity as? MassConcentration
        #expect(close(try #require(micro), MassConcentration(5, .milligramsPerMilliliter)))
        let milli = try LabelConcentration(250, .millimolar).value.quantity as? MolarConcentration
        #expect(close(try #require(milli), MolarConcentration(0.25, .molar)))
    }

    /// The unit has to survive the trip: same symbol, same kind, same size as the calculators'.
    @Test(arguments: LabelConcentration.Unit.allCases) func everyUnitIsOneTheCalculatorsKnow(unit: LabelConcentration.Unit) throws {
        let choice = try #require(UnitChoice.anyConcentration.first { $0.symbol == unit.rawValue })
        #expect(choice.value(3) == (try LabelConcentration(3, unit)).value)
        #expect(Copy.lookup("unit.\(unit.rawValue).other") != nil)
    }

    @Test(arguments: badNumbers) func impossibleLabelsAreRefused(number: Double) {
        #expect(throws: LabelConcentration.Problem.notPositive) { try LabelConcentration(number, .molar) }
    }

    @Test func percentByVolumeStopsAtAHundred() throws {
        #expect(throws: LabelConcentration.Problem.overOneHundredPercent) { try LabelConcentration(101, .percentVolumeVolume) }
        _ = try LabelConcentration(100, .percentVolumeVolume)
        _ = try LabelConcentration(120, .percentWeightVolume)
    }

    @Test func aDamagedConcentrationIsRefusedWhenRead() throws {
        let good = try JSONEncoder().encode(LabelConcentration(50, .molar))
        #expect(try JSONDecoder().decode(LabelConcentration.self, from: good) == LabelConcentration(50, .molar))
        let zero = Data(#"{"number":0,"unit":"M"}"#.utf8)
        #expect(throws: (any Error).self) { try JSONDecoder().decode(LabelConcentration.self, from: zero) }
    }

    // MARK: Lookup

    @Test func aReagentIsFoundByAnyOfItsNames() throws {
        let (kan, dye) = (try stock("Kan"), try stock("Loading dye", 6, .fold))
        let finder = StockFinder(stocks: [kan, dye], lexicon: lexicon)
        #expect(finder.bottles(of: "kanamycin") == .one(kan))
        #expect(finder.bottles(of: "loading dye") == .one(dye))
        #expect(finder.bottles(of: "ampicillin") == .none)
        #expect(finder.bottles(of: "") == .none)
    }

    @Test func twoBottlesAreAQuestion() throws {
        let (a, b) = (try stock("kan"), try stock("Kanamycin", 10))
        #expect(StockFinder(stocks: [a, b], lexicon: lexicon).bottles(of: "kanamycin") == .which([a, b]))
        #expect(lexicon.twins(of: a, in: [a, b]) == 2)
    }

    // MARK: Typing one in

    @Test func aDraftBecomesABottle() throws {
        var draft = StockDraft(name: "  Kan ", number: "1,000", unit: .microgramsPerMilliliter)
        draft.note = " "
        let stock = try draft.stock(among: [], locale: us)
        #expect(stock.name == "Kan")
        #expect(stock.concentration == (try LabelConcentration(1000, .microgramsPerMilliliter)))
        #expect(stock.note == nil)
    }

    @Test(arguments: [
        ("", "50", StockDraft.Problem.noName), ("kan", " ", .noNumber), ("kan", "1,5", .unreadable), ("kan", "0", .notPositive),
    ])
    func aDraftSaysWhatIsWrong(name: String, number: String, problem: StockDraft.Problem) {
        #expect(throws: problem) { try StockDraft(name: name, number: number).stock(among: [], locale: us) }
        #expect(StockText().problem(problem).contains("stock.") == false)
    }

    @Test func aTwinNeedsANote() throws {
        let kan = try stock("kan")
        var draft = StockDraft(name: "Kan", number: "50", made: nil)
        #expect(throws: StockDraft.Problem.twin) { try draft.stock(among: [kan], locale: us) }
        // A new bottle starts with today's date, which already tells it from one without.
        #expect(throws: Never.self) { try StockDraft(name: "Kan", number: "50").stock(among: [kan], locale: us) }
        draft.note = "Freezer 2"
        #expect(try draft.stock(among: [kan], locale: us).note == "Freezer 2")
    }

    @Test func changingABottleKeepsItTheSameBottle() throws {
        let kan = try stock("kan", 0.00001, .molar, note: "door")
        let draft = StockDraft(kan, locale: us)
        #expect(draft.number == "0.00001")
        #expect(try draft.stock(among: [kan], locale: us) == kan)
    }

    // MARK: Words

    @Test func theLabelIsShownAsWritten() throws {
        let text = StockText(quantities: QuantityText(locale: us))
        let stock = try stock("amp", 5000, .microgramsPerMilliliter, note: "door")
        #expect(text.label(stock) == "amp, 5,000\u{00A0}µg/mL, door")
        #expect(text.label(stock, spoken: true) == "amp, 5,000 micrograms per milliliter, door")
        #expect(text.concentration(try LabelConcentration(10, .fold)) == "10X")
    }

    @Test func bottlesAreInOrderOfName() throws {
        let shelf = [try stock("Tris"), try stock("kan", 100), try stock("Kan", 50), try stock("amp")]
        #expect(shelf.onShelf.map(\.name) == ["amp", "Kan", "kan", "Tris"])
    }
}
