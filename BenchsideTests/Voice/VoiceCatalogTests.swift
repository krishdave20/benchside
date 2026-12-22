import Foundation
import Testing

@testable import Benchside

@Suite struct VoiceCatalogTests {
    private func voice(_ id: String, _ language: String = "en-US", _ quality: VoiceOption.Quality = .basic) -> VoiceOption {
        VoiceOption(id: id, name: id, language: language, quality: quality)
    }

    @Test func betterQualityBeatsEverythingElse() {
        let ranked = VoiceOption.ranked(
            [voice("a"), voice("b", "en-US", .enhanced), voice("c", "en-GB", .premium)], systemDefault: "a")
        #expect(ranked.map(\.id) == ["c", "b", "a"])
    }

    @Test func amongEqualsAmericanThenTheSystemDefaultWins() {
        let ranked = VoiceOption.ranked([voice("a", "en-AU"), voice("b"), voice("c")], systemDefault: "c")
        #expect(ranked.map(\.id) == ["c", "b", "a"])
    }

    @Test func otherLanguagesAreLeftOut() {
        #expect(VoiceOption.ranked([voice("a", "fr-FR", .premium)], systemDefault: nil).isEmpty)
    }

    @MainActor @Test func aMissingChoiceFallsBackToTheBestVoice() async throws {
        let name = "voice-tests-\(UUID().uuidString)"
        let defaults = try #require(UserDefaults(suiteName: name))
        defer { defaults.removePersistentDomain(forName: name) }
        let catalog = VoiceCatalog(defaults: defaults)
        await catalog.refresh()
        catalog.chosenID = "deleted-voice"
        #expect(catalog.current == catalog.options.first)
        #expect(VoiceCatalog(defaults: defaults).chosenID == "deleted-voice")
    }
}
