import Foundation
import Testing

@testable import Benchside

@Suite struct SettingsTests {
    private func strings(_ table: String) throws -> [String: String] {
        let url = try #require(Bundle.main.url(forResource: table, withExtension: "strings", subdirectory: "en.lproj")
            ?? Bundle.main.url(forResource: table, withExtension: "strings"))
        return try #require(NSDictionary(contentsOf: url) as? [String: String])
    }

    @Test func everythingListedHasText() {
        var keys = Feature.allCases.flatMap { ["feature.\($0.rawValue)", "feature.\($0.rawValue).body"] }
        keys += News.allCases.flatMap { ["news.\($0.rawValue)", "news.\($0.rawValue).body"] }
        keys += PageStyle.allCases.map { "look.page.\($0.rawValue)" }
        keys += PaperStyle.allCases.map { "look.paper.\($0.rawValue)" }
        keys += FlaskLiquid.allCases.flatMap { ["look.liquid.\($0.rawValue)", "look.liquid.\($0.rawValue).color"] }
        keys += FlaskOutfit.allCases.map { "look.outfit.\($0.rawValue)" }
        keys += (1...SettingsFooter.lines).map { "settings.foot.\($0)" }
        keys += (Trick.all + [.surprise]).map { "about.tap.\($0.name)" }
        for key in keys { #expect(Copy.lookup(key) != nil, "\(key)") }
    }

    /// The names in people's saved settings. Changing one would undo their choice.
    @Test func savedChoicesKeepTheirNames() {
        #expect(PageStyle.key == "page.style")
        #expect(PageStyle.allCases.map(\.rawValue) == ["system", "light", "dark"])
        #expect(PaperStyle.allCases.map(\.rawValue) == ["grid", "lined", "dots"])
        #expect(FlaskLiquid.allCases.map(\.rawValue) == ["copperSulfate", "phenolRed", "gfp", "lbBroth"])
        #expect(FlaskOutfit.allCases.map(\.rawValue) == ["none", "goggles", "partyHat"])
    }

    /// With jokes off, nothing may cheer. A new friendly line needs a plain one too.
    @Test func everyFriendlyLineHasAPlainOne() throws {
        for table in ["Localizable", "Timers", "Calculators", "Stocks", "Sessions", "Settings", "Notebook"] {
            for (key, text) in try strings(table) where text.contains("!") {
                #expect(Copy.plain(key) != nil, "\(key): \(text)")
            }
        }
        for (key, text) in try strings("Plain") {
            #expect(!text.contains("!"), "\(key): \(text)")
            #expect(Copy.lookup(key) != nil, "\(key) replaces nothing")
        }
    }

    @Test @MainActor func aNameIsKeptAsTyped() {
        #expect(MyNamePage.saved("Ada ") == "Ada ")
        #expect(MyNamePage.saved("  ") == nil)
        #expect(MyNamePage.saved("") == nil)
    }

    @Test func theWebsiteAddressIsSafe() {
        #expect(AppFacts.website?.scheme == "https")
    }

    @Test func theFlaskHasATrickForEveryTap() {
        #expect(Trick.after(taps: 0) == nil)
        #expect(Trick.after(taps: 1) == Trick.all.first)
        #expect(Trick.after(taps: Trick.all.count + 1) == Trick.all.first)
        #expect(Trick.after(taps: 20) == .surprise)
    }
}
