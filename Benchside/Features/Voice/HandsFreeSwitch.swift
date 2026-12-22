import SwiftUI

/// Turns hands-free on and off. It sits on the Bench screen, not in Settings, because a
/// microphone that stays on should be one tap from off.
struct HandsFreeSwitch: View {
    let flow: VoiceFlow

    var body: some View {
        Toggle(isOn: Binding(get: { flow.isHandsFree }, set: { flow.setHandsFree($0) })) {
            VStack(alignment: .leading, spacing: 2) {
                Text(Copy.text("handsFree.title")).font(.system(.headline, design: .rounded, weight: .bold))
                Text(Copy.text(caption))
                    .font(.subheadline)
                    .foregroundStyle(Look.faintInk)
            }
        }
        .tint(Look.accent)
        .frame(minHeight: 52)
    }

    /// Says "listening" only while that is true.
    private var caption: String {
        guard flow.isHandsFree else { return "handsFree.off" }
        return flow.activity == .still ? "handsFree.paused" : "handsFree.on"
    }
}
