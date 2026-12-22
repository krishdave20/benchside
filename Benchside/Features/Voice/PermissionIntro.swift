import SwiftUI

/// Shown once, before iOS asks for the microphone and speech recognition.
struct PermissionIntro: View {
    let flow: VoiceFlow

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 16) {
                Labware(kind: .flask, mood: .listening).frame(height: 110)
                Text(Copy.text("permission.title"))
                    .font(Look.title())
                    .accessibilityAddTraits(.isHeader)
                Text(Copy.text("permission.body")).font(.title3)
                Text(Copy.text("permission.system")).foregroundStyle(Look.faintInk)
            }
            .frame(maxWidth: .infinity, alignment: .leading)
            .padding(24)
        }
        .safeAreaInset(edge: .bottom) {
            VStack(spacing: 12) {
                Button { flow.acceptPermissionIntro() } label: {
                    Text(Copy.text("permission.continue")).frame(maxWidth: .infinity)
                }
                .buttonStyle(InkButtonStyle(isProminent: true))
                Button(Copy.text("permission.type")) { flow.declinePermissionIntro() }
                    .frame(minHeight: 44)
            }
            .font(.headline)
            .padding(24)
        }
        .foregroundStyle(Look.ink)
        .presentationBackground { PageBackground() }
        .presentationDetents([.large])
    }
}
