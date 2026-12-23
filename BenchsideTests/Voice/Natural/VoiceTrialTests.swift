import Foundation
import Testing

@testable import Benchside

/// Not a pass or fail check but a measurement, for a real phone. It skips itself unless the model
/// files are in the app's Documents folder. `docs/VOICE_TRIAL.md` has the steps.
@Suite struct VoiceTrialTests {
    @Test(
        .enabled(if: NaturalSpeechMaker.isAvailable, "built without the SpeechRuntime package"),
        .enabled(if: !VoiceTrial.found().isEmpty, "no model files in Documents/voice-trial"),
        .timeLimit(.minutes(10)))
    func measureNaturalVoices() async throws {
        var lines = ["Natural voice trial, iOS \(ProcessInfo.processInfo.operatingSystemVersionString)"]
        for model in VoiceTrial.found() {
            let measured = try await VoiceTrial().measure(model)
            print(measured.joined(separator: "\n"))
            lines += measured
        }
        // A copy to fetch, because the log of a test on a phone is easy to lose.
        let report = VoiceTrial.folder.appending(path: "results.txt")
        try lines.joined(separator: "\n").write(to: report, atomically: true, encoding: .utf8)
    }
}
