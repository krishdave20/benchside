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
}
