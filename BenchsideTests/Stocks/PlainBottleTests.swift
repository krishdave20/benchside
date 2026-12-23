import Foundation
import Lexicon
import Testing

@testable import Benchside

/// Bottles whose label gives no concentration: media, buffers, ethanol.
@MainActor struct PlainBottleTests {
    private let us = Locale(identifier: "en_US")
    private let lexicon: LabLexicon
    private let medium = Stock(name: "Example medium", note: "door")

    init() throws { lexicon = try .bundled() }

    // MARK: Saved files

    @Test func bottlesFromBeforeStillOpen() throws {
        let old = Data(#"{"id":"6F1A3C52-6C0B-4B0E-9C55-0B0E6E0D4A11","name":"Kan","concentration":{"number":50,"unit":"mg/mL"}}"#.utf8)
        #expect(try JSONDecoder().decode(Stock.self, from: old).concentration == LabelConcentration(50, .milligramsPerMilliliter))
        #expect(try JSONDecoder().decode(Stock.self, from: JSONEncoder().encode(medium)) == medium)
        // A damaged concentration must not quietly turn into none.
        let broken = Data(#"{"id":"6F1A3C52-6C0B-4B0E-9C55-0B0E6E0D4A11","name":"Kan","concentration":{"number":0,"unit":"mg/mL"}}"#.utf8)
        #expect(throws: (any Error).self) { try JSONDecoder().decode(Stock.self, from: broken) }
    }

    @Test func usedBottlesKeepWhatTheLabelSaid() throws {
        let kan = Stock(name: "Kan", concentration: try LabelConcentration(50, .milligramsPerMilliliter))
        for stock in [kan, medium] {
            let used = UsedBottle(stock, for: Material(name: stock.name), at: ProtocolFixtures.start)
            let back = try JSONDecoder().decode(UsedBottle.self, from: JSONEncoder().encode(used))
            #expect(back == used && back.concentration == stock.concentration)
        }
    }

    // MARK: Words and the form

    @Test func theLabelHasNoGapWhereTheNumberWouldBe() {
        let text = StockText(quantities: QuantityText(locale: us))
        #expect(text.label(medium) == "Example medium, door")
        #expect(text.label(Stock(name: "Ethanol")) == "Ethanol" && text.strength(medium) == nil)
    }

    @Test func aBlankNumberIsABottleWithoutOne() throws {
        let stock = try StockDraft(name: "Ethanol", number: " ", made: nil).stock(among: [], locale: us)
        #expect(stock.concentration == nil)
        #expect(try StockDraft(stock, locale: us).stock(among: [stock], locale: us) == stock)
        #expect(throws: StockDraft.Problem.twin) { try StockDraft(name: "ethanol", made: nil).stock(among: [stock], locale: us) }
    }

    // MARK: Where a number is needed

    @Test func noCalculatorTakesIt() {
        for calculator in [Calculator.dilution, .antibiotic, .serialDilution, .digest] {
            var form = CalculatorForm(calculator)
            let isUsed = form.use(medium, locale: us)
            #expect(!form.canUse(medium) && !isUsed && form.bottle == nil, "\(calculator)")
        }
    }

    @Test func itNeverAnswersForAStrength() throws {
        let matcher = MaterialMatcher(stocks: [medium], lexicon: lexicon)
        #expect(matcher.bottles(for: Material(name: "Example medium")) == [medium])
        #expect(matcher.bottles(for: Material(name: "10X Example medium")).isEmpty)
        #expect(matcher.bottles(for: Material(name: "Example medium", concentration: try LabelConcentration(2, .fold).value)).isEmpty)
    }

    @Test func aRecipeSaysWhatIsMissingFromTheLabel() throws {
        let shelf = ItemKeeper(store: FakeItemStore<Stock>())
        shelf.put(medium)
        let lab = LabThings(inMemory: true)
        let part = Recipe.Part(name: "Example medium", amount: .concentration(try LabelConcentration(1, .fold)))
        let recipe = Recipe(name: "Test mix", volume: Volume(100, .milliliters), parts: [part])
        let line = lab.check(recipe, shelf: shelf, lexicon: lexicon).lines[0]
        #expect(line.finding == .noStrength([medium]) && RecipeText().problem(line) == Copy.text("recipe.noStrength"))
        // With an amount instead, any bottle does.
        let poured = Recipe(name: "Test mix", volume: recipe.volume, parts: [.init(name: part.name, amount: .volume(Volume(5, .milliliters)))])
        #expect(lab.check(poured, shelf: shelf, lexicon: lexicon).isReady)
    }

    // MARK: Voice

    @Test(arguments: ["none", "no concentration", "there isn't one", "it doesn't have one", "the label has none"])
    func noneIsAnAnswer(said: String) async throws {
        let shelf = ItemKeeper(store: FakeItemStore<Stock>())
        let flow = try flow(shelf)
        flow.submit(typed: "add a bottle of ethanol")
        await settle()
        #expect(shelf.items.isEmpty)
        flow.submit(typed: said)
        await settle()
        guard case .thing(.confirm) = flow.conversation.phase else { Issue.record("\(said): \(flow.conversation.phase)"); return }
        flow.submit(typed: "yes")
        await settle()
        #expect(shelf.items.map(\.name) == ["ethanol"] && shelf.items.first?.concentration == nil)
    }

    private func flow(_ shelf: ItemKeeper<Stock>) throws -> VoiceFlow {
        let waits = FakeClock()
        let flow = VoiceFlow(
            parser: IntentParser(lexicon: lexicon), listener: FakeListener(), speaker: FakeSpeaker(), phrases: [], wait: { await waits.wait($0) })
        let profile = ProfileKeeper(defaults: try #require(UserDefaults(suiteName: "plain.\(UUID())")))
        let book = LocationBook(keeper: ItemKeeper(store: FakeItemStore<Location>()), holders: [shelf])
        flow.things = ThingDesk([ShelfHandler(shelf: shelf, book: book, profile: profile, lexicon: lexicon)])
        return flow
    }
}
