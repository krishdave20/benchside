import Foundation
import Testing

@testable import Benchside

struct ProfileTests {
    @Test(arguments: [
        ("Ada", "A"), ("Ada Test", "AT"), ("Ada-Marie Test", "AMT"), ("émile zed", "ÉZ"), ("  Ada   Test ", "AT"),
        ("Ада Тест", "АТ"), ("Ada \"Pip\" O'Test 3rd", "APO"),
    ]) func initialsComeFromTheName(name: String, initials: String) {
        #expect(Profile.initials(of: name) == initials)
    }

    /// First letters are not how these names are shortened, so the field stays empty.
    @Test(arguments: ["测试", "テスト", "اختبار", "Ada 测试", "", " - ", "42"]) func someNamesHaveNone(name: String) {
        #expect(Profile.initials(of: name) == nil)
    }

    @Test @MainActor func theFirstTypedInitialsAreRemembered() throws {
        let suite = "profile.\(UUID())"
        let defaults = try #require(UserDefaults(suiteName: suite))
        defer { defaults.removePersistentDomain(forName: suite) }
        let keeper = ProfileKeeper(defaults: defaults)
        #expect(keeper.profile.initials == nil)
        keeper.remember(initials: nil)
        keeper.remember(initials: "AT")
        // A labmate's, on a bottle they made.
        keeper.remember(initials: "BZ")
        #expect(ProfileKeeper(defaults: defaults).profile.initials == "AT")
    }

    @Test @MainActor func initialsFromANameAreNotReplacedByALabmates() throws {
        let suite = "profile.\(UUID())"
        let defaults = try #require(UserDefaults(suiteName: suite))
        defer { defaults.removePersistentDomain(forName: suite) }
        let keeper = ProfileKeeper(defaults: defaults)
        keeper.profile.name = "Ada Test"
        keeper.remember(initials: "BZ")
        #expect(keeper.profile.initials == "AT")
    }

    // MARK: Older and newer profiles

    @Test func aProfileFromBeforeAccountsStillLoads() throws {
        let old = Data(#"{"name":"Ada Test","typedInitials":"AX"}"#.utf8)
        let profile = try JSONDecoder().decode(Profile.self, from: old)
        #expect(profile == Profile(name: "Ada Test", typedInitials: "AX"))
        #expect(profile.fields.isEmpty && profile.experience == nil && !profile.isAccount)
        #expect(try JSONDecoder().decode(Profile.self, from: Data("{}".utf8)) == Profile())
    }

    @Test func aFieldThisVersionDoesNotKnowIsLeftOut() throws {
        let new = Data(#"{"name":"Ada","fields":["chemistry","alchemy"],"experience":"wizard","isAccount":true}"#.utf8)
        #expect(try JSONDecoder().decode(Profile.self, from: new) == Profile(name: "Ada", fields: [.chemistry], isAccount: true))
    }

    @Test func everythingIsSaved() throws {
        let full = Profile(
            name: "Ada Test", typedInitials: "AX", fields: [.plantBiology, .teachingLab], experience: .justStarted, isAccount: true)
        #expect(try JSONDecoder().decode(Profile.self, from: JSONEncoder().encode(full)) == full)
    }

    /// The bundled protocol files and saved profiles hold these words.
    @Test func theSavedWordsNeverChange() {
        #expect(LabField.allCases.map(\.rawValue) == [
            "microbiology", "cellCulture", "molecularBiology", "proteinBiochemistry", "chemistry", "microscopyHistology",
            "plantBiology", "teachingLab",
        ])
        #expect(ResearchExperience.allCases.map(\.rawValue) == ["justStarted", "someExperience", "experienced"])
    }
}
