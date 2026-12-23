import SwiftUI

/// Why a step is there, as the person or their mentor wrote it. Folded away until it is tapped, so
/// the step itself stays the only thing on the page.
struct WhyNote: View {
    let why: String
    @State private var isOpen = false
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    var body: some View {
        VStack(alignment: .leading, spacing: 6) {
            Button { withAnimation(reduceMotion ? nil : .snappy) { isOpen.toggle() } } label: {
                HStack(spacing: 8) {
                    Text(Copy.text("protocol.why.open")).font(.system(.headline, design: .rounded, weight: .semibold))
                    Image(systemName: "chevron.down").font(.subheadline.bold()).rotationEffect(.degrees(isOpen ? 180 : 0))
                        .accessibilityHidden(true)
                }
                .foregroundStyle(Look.accent)
                .frame(minHeight: 44)
                .contentShape(Rectangle())
            }
            .buttonStyle(.plain)
            .accessibilityValue(Copy.text(isOpen ? "protocol.why.shown" : "protocol.why.hidden"))
            if isOpen { Text(why).font(.title3).transition(.opacity) }
        }
    }
}
