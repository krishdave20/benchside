import SwiftUI

/// Who Erlen is. The flask says something silly at each tap.
struct AboutErlen: View {
    private enum Part: String, CaseIterable, Identifiable {
        case name, parents, privacy, use
        var id: Self { self }
    }

    @State private var taps = 0

    var body: some View {
        SettingsScroll(title: "settings.about") {
            VStack(spacing: 14) {
                // The space is kept from the start, so the page does not jump at the first tap.
                Text(Trick.after(taps: taps)?.line ?? Copy.text("about.poke"))
                    .font(Look.title(.title3))
                    .multilineTextAlignment(.center)
                    .frame(maxWidth: .infinity, minHeight: 56)
                    .accessibilityAddTraits(.updatesFrequently)
                ErlenOnBench(taps: $taps, height: 190)
            }
            InkSheet(items: Part.allCases) { part in
                SettingsText(
                    title: Copy.text("about.\(part.rawValue)"), text: Copy.text("about.\(part.rawValue).body"))
            }
        }
    }
}
