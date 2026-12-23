import Foundation
import Lexicon
import Testing

@testable import Benchside

/// The recipes and names here are made up.
@MainActor struct RecipeTests {
    private let us = Locale(identifier: "en_US")
    private let lexicon: LabLexicon
    private let shelf = ItemKeeper(store: FakeItemStore<Stock>())
    private let store = FakeItemStore<Recipe>()
    private let lab: LabThings

    init() throws {
        lexicon = try .bundled()
        lab = LabThings(recipes: store)
    }

    private func part(_ name: String, _ number: Double, _ unit: LabelConcentration.Unit) throws -> Recipe.Part {
        Recipe.Part(name: name, amount: .concentration(try LabelConcentration(number, unit)))
    }

    private func bottle(_ name: String, _ number: Double, _ unit: LabelConcentration.Unit) throws -> Stock {
        let stock = Stock(name: name, concentration: try LabelConcentration(number, unit))
        shelf.put(stock)
        return stock
    }

    private func check(_ parts: [Recipe.Part], making: Volume = Volume(100, .milliliters)) -> RecipeCheck {
        lab.check(Recipe(name: "Test mix", volume: Volume(100, .milliliters), parts: parts), making: making, shelf: shelf, lexicon: lexicon)
    }

    /// By hand: 50 µg/mL × 100 mL = 5000 µg = 5 mg, and 5 mg at 50 mg/mL is 0.1 mL.
    @Test func theVolumeComesFromTheLabel() throws {
        let kan = try bottle("Kan", 50, .milligramsPerMilliliter)
        let result = check([try part("kanamycin", 50, .microgramsPerMilliliter)])
        guard case .ready(let uses) = result.lines[0].finding else { Issue.record("\(result.lines)"); return }
        #expect(uses.map(\.stock) == [kan] && result.isReady)
        #expect(abs(try #require(uses[0].volume).value(in: .microliters) - 100) < 1e-6)
        let half = check([try part("kanamycin", 50, .microgramsPerMilliliter)], making: Volume(50, .milliliters))
        guard case .ready(let less) = half.lines[0].finding else { Issue.record("\(half.lines)"); return }
        #expect(abs(try #require(less[0].volume).value(in: .microliters) - 50) < 1e-6)
    }

    @Test func whatIsMissingIsListedWithTheReason() throws {
        _ = try bottle("Tris", 1, .millimolar)
        _ = try bottle("Kan", 50, .milligramsPerMilliliter)
        let result = check([
            try part("Tris", 10, .millimolar), try part("Kan", 1, .millimolar), try part("Test dye", 1, .fold),
        ])
        #expect(result.missing.count == 3 && !result.isReady)
        guard case .tooWeak = result.lines[0].finding, case .otherUnits = result.lines[1].finding,
            case .notSaved = result.lines[2].finding
        else { Issue.record("\(result.lines)"); return }
        #expect(RecipeText().problem(result.lines[1])?.contains("mg/mL") == true)
    }

    @Test func twoBottlesAreBothShown() throws {
        _ = try bottle("Kan", 50, .milligramsPerMilliliter)
        _ = try bottle("Kan", 100, .milligramsPerMilliliter)
        guard case .ready(let uses) = check([try part("Kan", 50, .microgramsPerMilliliter)]).lines[0].finding else {
            Issue.record("Both work."); return
        }
        #expect(uses.count == 2)
    }

    @Test func amountsScaleAndMustFit() throws {
        _ = try bottle("Test salt", 1, .molar)
        _ = try bottle("Test dye", 6, .fold)
        let parts = [
            Recipe.Part(name: "Test salt", amount: .mass(Mass(2, .grams))), Recipe.Part(name: "Test dye", amount: .volume(Volume(30, .milliliters))),
        ]
        let result = check(parts, making: Volume(50, .milliliters))
        guard case .mass(let mass) = result.lines[0].amount, case .volume(let volume) = result.lines[1].amount else {
            Issue.record("\(result.lines)"); return
        }
        #expect(abs(mass.value(in: .grams) - 1) < 1e-9 && abs(volume.value(in: .milliliters) - 15) < 1e-9)
        #expect(result.isReady)
        // 5X of a 6X dye takes 83.3 mL of 100, and with 30 mL more it no longer fits.
        let full = check([try part("Test dye", 5, .fold), parts[1]])
        #expect(full.isOverfull && !full.isReady)
    }

    @Test func theFormNeverAssumesAUnit() throws {
        var draft = RecipeDraft()
        #expect(throws: RecipeDraft.Problem.noName) { try draft.recipe(among: [], locale: us) }
        draft.name = "Test mix"
        #expect(throws: RecipeDraft.Problem.noVolume) { try draft.recipe(among: [], locale: us) }
        draft.volume = "500"
        #expect(throws: RecipeDraft.Problem.noParts) { try draft.recipe(among: [], locale: us) }
        draft.parts[0].name = "Tris"
        draft.parts[0].number = "10"
        #expect(throws: RecipeDraft.Problem.badAmount) { try draft.recipe(among: [], locale: us) }
        draft.parts[0].unit = .strength(.millimolar)
        draft.parts.append(.init())
        let recipe = try draft.recipe(among: [], locale: us)
        #expect(recipe.parts.count == 1 && recipe.volume == Volume(500, .milliliters))
        #expect(try RecipeDraft(recipe, locale: us).recipe(among: [recipe], locale: us) == recipe)
        #expect(throws: RecipeDraft.Problem.twin) { try draft.recipe(among: [Recipe(name: "test mix", volume: recipe.volume, parts: [])], locale: us) }
        #expect(try JSONDecoder().decode(Recipe.self, from: JSONEncoder().encode(recipe)) == recipe)
    }

    @Test func voiceAnswersFromTheSavedRecipes() throws {
        let handler = LabHandler(lab: lab, shelf: shelf, lexicon: lexicon)
        let parser = IntentParser(lexicon: lexicon)
        func ask(_ said: String) throws -> ThingPlan? {
            guard case .thing(let request) = parser.parse(said).intent else { return nil }
            return handler.plan(request)
        }
        #expect(try ask("what can I make?") == .refused(Copy.text("recipe.none")))
        lab.recipes.put(Recipe(name: "Test mix", volume: Volume(100, .milliliters), parts: [try part("Tris", 10, .millimolar)]))
        guard case .ready(let none, _, false)? = try ask("what can I make with my stocks") else { Issue.record("No answer."); return }
        #expect(none == Copy.text("recipe.answer.none"))
        guard case .ready(let missing, _, false)? = try ask("can I make the test mix") else { Issue.record("No answer."); return }
        #expect(missing.contains("Tris") && missing.contains(Copy.text("recipe.notSaved")))
        _ = try bottle("Tris", 1, .molar)
        guard case .ready(let all, _, false)? = try ask("what can I make") else { Issue.record("No answer."); return }
        #expect(all == Copy.text("recipe.answer", "Test mix"))
    }
}
