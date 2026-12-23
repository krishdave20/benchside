import SwiftUI

/// Before and after the bench: Erlen, one big way in, and a quiet door to the tools.
struct OutOfLabHome: View {
    let flow: VoiceFlow
    /// Chosen once, so the line does not change while someone reads it.
    @State private var line = Int.random(in: 1...8)
    /// Now and then he uses the person's name.
    @State private var usesName = Int.random(in: 0..<4) == 0
    @Environment(SessionLog.self) private var log
    @Environment(ProfileKeeper.self) private var keeper

    var body: some View {
        VStack(spacing: 28) {
            LogNotice()
            VStack(spacing: 14) {
                Labware(kind: .flask, mood: flow.mood).frame(height: 150)
                Text(title).font(Look.title(.title2)).multilineTextAlignment(.center)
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
            NavigationLink(value: HomePage.tools) {
                HStack(spacing: 6) {
                    Text(Copy.text("home.tools"))
                    Image(systemName: "chevron.forward").imageScale(.small).accessibilityHidden(true)
                }
                .font(.system(.title3, design: .rounded, weight: .semibold))
                .foregroundStyle(Look.accent)
                .padding(.horizontal, 24)
                .frame(minHeight: 48)
                .contentShape(Rectangle())
            }
            .buttonStyle(.plain)
        }
        .padding(.top, 12)
        // The first thing they see after telling him.
        .onChange(of: keeper.profile.isAccount) { _, isAccount in if isAccount { usesName = true } }
    }

    private var title: String {
        guard usesName, let name = keeper.profile.callName else { return Copy.text("idle.title.\(line)") }
        return Copy.text("idle.title.named", name)
    }
}
