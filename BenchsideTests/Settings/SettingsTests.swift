import Foundation
import SwiftUI
import Testing

@testable import Benchside

@Suite struct SettingsTests {
    private func strings(_ table: String) throws -> [String: String] {
        let url = try #require(Bundle.main.url(forResource: table, withExtension: "strings", subdirectory: "en.lproj")
            ?? Bundle.main.url(forResource: table, withExtension: "strings"))
        return try #require(NSDictionary(contentsOf: url) as? [String: String])
    }

    @Test @MainActor func everythingListedHasText() {
        var keys = Feature.allCases.flatMap { ["feature.\($0.rawValue)", "feature.\($0.rawValue).body"] }
        keys += News.allCases.flatMap { ["news.\($0.rawValue)", "news.\($0.rawValue).body"] }
        keys += ReleaseStage.allCases.flatMap { ["release.\($0.rawValue)", "release.\($0.rawValue).body"] }
        keys += PageStyle.allCases.map { "look.page.\($0.rawValue)" }
        keys += PaperStyle.allCases.map { "look.paper.\($0.rawValue)" }
        keys += FlaskLiquid.allCases.flatMap { ["look.liquid.\($0.rawValue)", "look.liquid.\($0.rawValue).color"] }
        keys += FlaskOutfit.allCases.map { "look.outfit.\($0.rawValue)" }
        keys += AccentChoice.allCases.map { "look.accent.\($0.rawValue)" } + AppIconChoice.allCases.map { "look.icon.\($0.rawValue)" }
        keys += (1...SettingsFooter.lines).map { "settings.foot.\($0)" }
        keys += Reply.all.map(\.key)
        for key in keys { #expect(Copy.lookup(key) != nil, "\(key)") }
    }

    /// The names in people's saved settings. Changing one would undo their choice.
    @Test func savedChoicesKeepTheirNames() {
        #expect(PageStyle.key == "page.style")
        #expect(PageStyle.allCases.map(\.rawValue) == ["system", "light", "dark"])
        #expect(PaperStyle.allCases.map(\.rawValue) == ["grid", "lined", "dots"])
        #expect(FlaskLiquid.allCases.map(\.rawValue) == ["copperSulfate", "phenolRed", "gfp", "lbBroth"])
        #expect(FlaskOutfit.allCases.map(\.rawValue) == ["none", "goggles", "partyHat", "labCoat"])
    }

    /// With jokes off, nothing may cheer. A new friendly line needs a plain one too.
    @Test func everyFriendlyLineHasAPlainOne() throws {
        for table in ["Localizable", "Timers", "Calculators", "Stocks", "Sessions", "Settings", "Notebook", "Protocols", "Locations", "Account", "MyWeek", "Reference", "Planning", "Calendars", "Backup", "Bench", "Tools", "Steps", "Fun"] {
            for (key, text) in try strings(table) where text.contains("!") {
                #expect(Copy.plain(key) != nil, "\(key): \(text)")
            }
        }
        for (key, text) in try strings("Plain") {
            #expect(!text.contains("!"), "\(key): \(text)")
            #expect(Copy.lookup(key) != nil, "\(key) replaces nothing")
        }
    }

    /// The first file that has a key wins, so a key in two files puts one page's words on another.
    @Test func noTwoFilesShareAKey() throws {
        var owner: [String: String] = [:]
        for table in ["Localizable", "Timers", "Calculators", "Stocks", "Sessions", "Settings", "Notebook", "Protocols", "Locations", "Account", "MyWeek", "Reference", "Planning", "Calendars", "Steps"] {
            for key in try strings(table).keys {
                #expect(owner[key] == nil, "\(key) is in \(owner[key] ?? "") and \(table)")
                owner[key] = table
            }
        }
    }

    @Test @MainActor func aNameIsKeptAsTyped() {
        #expect(ProfileLine.saved("Ada ") == "Ada ")
        #expect(ProfileLine.saved("  ") == nil)
        #expect(ProfileLine.saved("") == nil)
    }

    @Test func anIndoorVoiceKeepsTheJoke() {
        #expect(Calm.down("WHAT is beeping?! This. This is beeping!") == "What is beeping? This. This is beeping!")
        #expect(Calm.down("Gloves off... SNACK TIME!!!") == "Gloves off... snack time!")
        #expect(Calm.down("OD, doubling time and DNA.") == "OD, doubling time and DNA.")
        #expect(Calm.down("%1$@: %2$@ left.") == "%1$@: %2$@ left.")
    }

    /// A new shouted word has to join the list in `Calm`, or the switch would not turn it down.
    @Test func everyLoudLineCanBeTurnedDown() throws {
        let names: Set = ["DNA", "RNA", "GFP", "CFU", "NEW", "MB", "OD", "LB", "PI", "PDF", "IUPAC", "EDTA", "NH", "SO", "OK", "RTF", "IT", "PCR", "GC"]
        for table in ["Localizable", "Timers", "Calculators", "Stocks", "Sessions", "Settings", "Notebook", "Protocols", "Locations", "Account", "MyWeek", "Reference", "Planning", "Calendars", "Backup", "Bench", "Tools", "Steps", "Fun"] {
            for (key, text) in try strings(table) {
                let calm = Calm.down(text)
                #expect(!calm.contains("!!") && !calm.contains("?!") && !calm.contains("!?"), "\(key): \(calm)")
                for word in calm.split(whereSeparator: { !$0.isLetter }) where word.count > 1 && word.allSatisfy(\.isUppercase) {
                    #expect(names.contains(String(word)), "\(key): \(calm)")
                }
            }
        }
    }

    @Test func theWebsiteAddressIsSafe() {
        #expect(AppFacts.website?.scheme == "https")
    }

    @Test func pokesGoRoundInTheWebsitesOrder() {
        #expect(Reply.pokes.count == 10)
        #expect((0..<10).map { Reply.poke($0, filledWith: .gfp) } == Reply.pokes)
        #expect(Reply.poke(10, filledWith: .gfp) == Reply.pokes[0])
        #expect(Reply.pokes[6].move == .spin)
        #expect(Reply.pokes[8].mood == .asleep)
    }

    @Test func onlyBrothMakesHimTouchy() {
        let lines = (0..<11).map { Reply.poke($0, filledWith: .lbBroth) }
        #expect(lines.filter { $0 == .itIsBroth }.count == 1)
        #expect(lines.filter { $0 != .itIsBroth } == Reply.pokes)
    }

    /// The bubble keeps room for `Reply.all`, so a line missing there could make the page jump.
    @Test func everyChoiceGetsAnAnswer() {
        for outfit in FlaskOutfit.allCases { #expect(Reply.all.contains(Reply.wearing(outfit)), "\(outfit)") }
        for liquid in FlaskLiquid.allCases { #expect(Reply.all.contains(Reply.filled(with: liquid)), "\(liquid)") }
        #expect(Set(Reply.all.map(\.key)).count == Reply.all.count)
    }

    /// Nobody should have to tell the liquids apart by eye.
    @Test func everyLiquidNamesItsColor() throws {
        let colors: [FlaskLiquid: String] = [.copperSulfate: "Blue", .phenolRed: "Pink", .gfp: "Green", .lbBroth: "Yellow"]
        for liquid in FlaskLiquid.allCases {
            let (key, color) = ("look.liquid.\(liquid.rawValue).color", try #require(colors[liquid]))
            #expect(Copy.lookup(key)?.contains(color) == true)
            #expect(Copy.plain(key)?.contains(color) == true)
        }
    }

    @Test func littleMovementsAreOnUntilTurnedOff() {
        var values = EnvironmentValues()
        #expect(values.littleMovements)
        #expect(values.staysStill == values.accessibilityReduceMotion)
        values.littleMovements = false
        #expect(values.staysStill)
    }
}
