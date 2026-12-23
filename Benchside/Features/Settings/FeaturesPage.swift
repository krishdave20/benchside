import SwiftUI

/// The switches for what nobody needs, all off at first. What the app does otherwise is in `HowToPage`.
struct FeaturesPage: View {
    var body: some View {
        SettingsScroll(title: "settings.features") {
            VStack(alignment: .leading, spacing: 14) {
                Text(Copy.text("extras.body"))
                ExtrasPicker()
            }
        }
    }
}
