import SwiftUI

/// Before and after the bench: Erlen, one big way in, and a quiet door to the tools.
struct OutOfLabHome: View {
    let flow: VoiceFlow
    let open: (Pin) -> Void
    let openTools: () -> Void
    /// Chosen once, so the line does not change while someone reads it.
    @State private var line = Int.random(in: 1...8)
    @Environment(SessionLog.self) private var log

    var body: some View {
        VStack(spacing: 28) {
            LogNotice()
            VStack(spacing: 14) {
                Labware(kind: .flask, mood: flow.mood).frame(height: 150)
                Text(Copy.text("idle.title.\(line)")).font(Look.title(.title2)).multilineTextAlignment(.center)
            }
            Button { log.start() } label: {
                Text(Copy.text("home.start"))
                    .font(.system(.title2, design: .rounded, weight: .bold))
                    .frame(maxWidth: .infinity, minHeight: 88)
            }
            .buttonStyle(InkButtonStyle(isProminent: true))
            NavigationLink(value: HomePage.plan) {
                Label(Copy.text("plan.title"), systemImage: "calendar.day.timeline.left").frame(maxWidth: .infinity)
            }
            .buttonStyle(InkButtonStyle())
            ComingUp()
            ToolsDoor(open: open, openTools: openTools) { title, names in
                VStack(spacing: 2) {
                    HStack(spacing: 6) {
                        Text(title)
                        Image(systemName: names == nil ? "chevron.forward" : "chevron.up.chevron.down")
                            .imageScale(.small)
                            .accessibilityHidden(true)
                    }
                    .font(.system(.title3, design: .rounded, weight: .semibold))
                    .foregroundStyle(Look.accent)
                    if let names { Text(names).font(.subheadline).foregroundStyle(Look.faintInk).lineLimit(2) }
                }
                .multilineTextAlignment(.center)
                .padding(.horizontal, 24)
                .frame(minHeight: 48)
                .contentShape(Rectangle())
            }
            .buttonStyle(.plain)
        }
        .padding(.top, 12)
    }
}
