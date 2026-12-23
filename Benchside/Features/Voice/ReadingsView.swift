import SwiftUI

/// The two things it could have been, with a button for each.
struct ReadingsView: View {
    let flow: VoiceFlow
    let readings: Conversation.Readings

    var body: some View {
        Text(Copy.text(readings.wasUnclear ? "choose.unclear" : "choose.which"))
            .font(Look.title())
            .accessibilityAddTraits(.isHeader)
        ForEach(Array(readings.options.enumerated()), id: \.offset) { index, option in
            Button { flow.choose(index) } label: {
                // Numbered, because "the second one" is quicker to say than all of it.
                Text("\(index + 1). \(option)")
                    .multilineTextAlignment(.leading)
                    .frame(maxWidth: .infinity, minHeight: 44, alignment: .leading)
            }
            .buttonStyle(InkButtonStyle())
        }
        Button(Copy.text("choose.neither")) { flow.reject() }.buttonStyle(InkButtonStyle())
    }
}
