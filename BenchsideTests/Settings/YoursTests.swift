import Foundation
import Testing

@testable import Benchside

/// What somebody can change about Erlen.
@Suite struct YoursTests {
    /// How far apart two colors are in brightness, from the web accessibility guidelines. Text needs 4.5.
    private func contrast(_ a: UInt32, _ b: UInt32) -> Double {
        func brightness(_ hex: UInt32) -> Double {
            let parts = [16, 8, 0].map { shift -> Double in
                let part = Double((hex >> UInt32(shift)) & 0xFF) / 255
                return part <= 0.04045 ? part / 12.92 : pow((part + 0.055) / 1.055, 2.4)
            }
            return 0.2126 * parts[0] + 0.7152 * parts[1] + 0.0722 * parts[2]
        }
        let (light, dark) = (max(brightness(a), brightness(b)), min(brightness(a), brightness(b)))
        return (light + 0.05) / (dark + 0.05)
    }

    /// The other colors are the page, a card and the words on a button, as in `Look`.
    @Test(arguments: AccentChoice.allCases) func everyAccentCanBeRead(choice: AccentChoice) {
        for other: UInt32 in [0xF1F6EC, 0xFFFFFF] { #expect(contrast(choice.hex.light, other) >= 4.5) }
        for other: UInt32 in [0x1D332D, 0x274239] { #expect(contrast(choice.hex.dark, other) >= 4.5) }
    }

    @Test func savedNamesStay() {
        #expect(AccentChoice.allCases.map(\.rawValue) == ["rust", "blue", "green", "plum", "pink"])
        #expect(
            AppIconChoice.allCases.compactMap(\.asset)
                == ["IconGoggles", "IconLabCoat", "IconPartyHat", "IconPhenolRed", "IconGfp"],
            "These are in the asset catalog and in the project's settings.")
        #expect(AppIconChoice.named(nil) == .classic)
        #expect(AppIconChoice.named("IconGfp") == .gfp)
        #expect(AppIconChoice.named("Gone") == .classic)
    }

    @Test func aBlankNameGivesHimHisOwnBack() {
        #expect(FlaskName.shown("") == "Erlen")
        #expect(FlaskName.shown("   ") == "Erlen")
        #expect(FlaskName.shown(" Bubbles ") == "Bubbles")
    }

    @Test(arguments: LittleSounds.allCases) func soundsAreWholeFiles(sound: LittleSounds) {
        let wave = sound.wave
        #expect(wave.prefix(4) == Data("RIFF".utf8))
        // The length in the header, counted after the first eight bytes.
        let length = wave[4..<8].reversed().reduce(0) { $0 << 8 | Int($1) }
        #expect(length == wave.count - 8)
        #expect(wave.count > 44)
    }

    // MARK: Usual units

    @Test func unitsAreSaved() throws {
        let defaults = try #require(UserDefaults(suiteName: UUID().uuidString))
        #expect(UsualUnits.saved(in: defaults) == UsualUnits())
        let units = UsualUnits(volume: "µL", concentration: "mM", mass: "µg")
        units.save(to: defaults)
        #expect(UsualUnits.saved(in: defaults) == units)
    }

    @Test func aCalculatorStartsWithTheUsualUnit() throws {
        func symbol(_ form: CalculatorForm, _ field: Field) throws -> String? {
            form.unit(try #require(form.lines.first { $0.field == field }))?.symbol
        }
        let units = UsualUnits(volume: "µL", concentration: "mM")
        var form = CalculatorForm(.dilution, usual: units)
        #expect(try symbol(form, .finalVolume) == "µL")
        // Both or neither, so that stock and target never start as two kinds.
        #expect(try symbol(form, .stockConcentration) == "mM")
        #expect(try symbol(form, .targetConcentration) == "mM")

        // A unit picked by hand wins.
        let volume = try #require(form.lines.first { $0.field == .finalVolume })
        form.setUnit(try #require(volume.units.first { $0.symbol == "mL" }), for: volume)
        #expect(try symbol(form, .finalVolume) == "mL")
        #expect(try symbol(CalculatorForm(.dilution, remembering: form.entries, usual: units), .finalVolume) == "mL")

        // Without a usual one, nothing changes.
        #expect(try symbol(CalculatorForm(.dilution), .finalVolume) == "mL")
    }

    /// Numbers brought back must come back with the units they were typed in.
    @Test func lastTimesNumbersKeepTheirUnits() throws {
        var form = CalculatorForm(.dilution, usual: UsualUnits(volume: "µL"))
        form.setText("10", for: .finalVolume)
        var last = form.entries
        last.shown = ["finalVolume": "µL"]
        var later = CalculatorForm(.dilution, usual: UsualUnits(volume: "mL"))
        later.entries = last
        later.restoreUnits(from: last)
        let volume = try #require(later.lines.first { $0.field == .finalVolume })
        #expect(later.unit(volume)?.symbol == "µL")
    }
}
