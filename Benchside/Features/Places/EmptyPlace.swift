import SwiftUI

/// A part of the app that isn't built yet, and says so.
struct EmptyPlace: View {
    let name: String
    let labware: Labware.Kind
    var mood: Labware.Mood = .asleep

    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(spacing: 20) {
                    Labware(kind: labware, mood: mood).frame(height: 200)
                    Text(Copy.text("empty.\(name).title"))
                        .font(Look.title())
                        .accessibilityAddTraits(.isHeader)
                    Text(Copy.text("empty.\(name).body"))
                        .font(.title3)
                        .foregroundStyle(Look.faintInk)
                }
                .multilineTextAlignment(.center)
                .foregroundStyle(Look.ink)
                .frame(maxWidth: .infinity)
                .padding(28)
                .padding(.top, 24)
            }
            .scrollBounceBehavior(.basedOnSize)
            .background { PageBackground() }
            .navigationTitle(Copy.text("tab.\(name)"))
        }
    }
}
