import Lexicon
import SwiftUI

@main
struct BenchsideApp: App {
    /// `@State` keeps one flow alive for as long as the app runs. A plain property would be
    /// rebuilt whenever SwiftUI makes the struct again.
    @State private var flow = Self.makeFlow()

    var body: some Scene {
        WindowGroup {
            if let flow {
                ListenView(flow: flow)
            } else {
                ContentUnavailableView(Copy.text("app.noVocabulary"), systemImage: "exclamationmark.triangle")
            }
        }
    }

    private static func makeFlow() -> VoiceFlow? {
        guard let lexicon = try? LabLexicon.bundled() else { return nil }
        return VoiceFlow(
            parser: IntentParser(lexicon: lexicon), listener: OnDeviceListener(), speaker: SpeechReader(),
            // Until the field question arrives in stage 7, everyone gets the phase 0 toolkits.
            phrases: lexicon.contextualStrings(for: [.core, .molecular, .microbialCulture, .cellCulture]),
            alwaysNeedsYes: {
                // At the largest text sizes a read-back may need scrolling, so a number could
                // be out of sight when the time runs out.
                UIAccessibility.isVoiceOverRunning
                    || UIApplication.shared.preferredContentSizeCategory.isAccessibilityCategory
            })
    }
}
