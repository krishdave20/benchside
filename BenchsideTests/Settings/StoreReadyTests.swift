import Foundation
import Testing

@testable import Benchside

/// What App Review refuses an app for before anybody has looked at it.
struct StoreReadyTests {
    /// Every kind of system data the app reads needs a reason on record, and the app collects nothing.
    @Test func thePrivacyManifestIsInTheAppAndComplete() throws {
        let url = try #require(Bundle.main.url(forResource: "PrivacyInfo", withExtension: "xcprivacy"))
        let manifest = try #require(NSDictionary(contentsOf: url) as? [String: Any])
        #expect(manifest["NSPrivacyTracking"] as? Bool == false)
        #expect((manifest["NSPrivacyCollectedDataTypes"] as? [Any])?.isEmpty == true)
        let used = try #require(manifest["NSPrivacyAccessedAPITypes"] as? [[String: Any]])
        let reasons = Dictionary(uniqueKeysWithValues: used.compactMap { entry in
            (entry["NSPrivacyAccessedAPIType"] as? String).map { ($0, entry["NSPrivacyAccessedAPITypeReasons"] as? [String] ?? []) }
        })
        // Its own settings, and the dates and sizes of its own files. The speech engine reads those too.
        #expect(reasons == [
            "NSPrivacyAccessedAPICategoryUserDefaults": ["CA92.1"], "NSPrivacyAccessedAPICategoryFileTimestamp": ["C617.1"],
        ])
    }

    @Test(arguments: ["NSMicrophoneUsageDescription", "NSSpeechRecognitionUsageDescription", "NSCalendarsFullAccessUsageDescription"])
    func everyPermissionSaysWhatItIsFor(key: String) throws {
        #expect(try #require(Bundle.main.object(forInfoDictionaryKey: key) as? String).count > 30)
    }

    /// The app only makes checksums, so it has no encryption to declare.
    @Test func theEncryptionQuestionIsAnswered() {
        #expect(Bundle.main.object(forInfoDictionaryKey: "ITSAppUsesNonExemptEncryption") as? Bool == false)
    }

    @Test func thePrivacyPolicyIsOnTheWebsite() throws {
        let policy = try #require(AppFacts.privacyPolicy), site = try #require(AppFacts.website)
        #expect(policy.scheme == "https" && policy.host() == site.host())
    }
}
