import SwiftUI

/// Who Erlen is. The flask says something silly at each tap.
struct AboutErlen: View {
    @State private var taps = 0

    var body: some View {
        List {
            Section {
                VStack(spacing: 14) {
                    // The space is kept from the start, so the page does not jump at the first tap.
                    Text(Trick.after(taps: taps)?.line ?? Copy.text("about.poke"))
                        .font(Look.title(.title3))
                        .multilineTextAlignment(.center)
                        .frame(maxWidth: .infinity, minHeight: 56)
                        .accessibilityAddTraits(.updatesFrequently)
                    ErlenOnBench(taps: $taps, height: 190)
                }
                .onThePage()
            }
            Section {
                ForEach(["name", "parents", "privacy", "use"], id: \.self) { part in
                    SettingsText(title: Copy.text("about.\(part)"), text: Copy.text("about.\(part).body"))
                }
            }
            .listRowBackground(Look.card)
        }
        .settingsPage("settings.about")
    }
}
