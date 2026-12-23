import SwiftUI

/// Before and after the bench: Erlen, one big way in, and a quiet door to the tools.
struct OutOfLabHome: View {
    let flow: VoiceFlow
    /// How much of this shows before it has to be scrolled.
    let room: CGFloat
    let open: (Pin) -> Void
    let openTools: () -> Void
    /// Some of the fun is on, so there is a way in, up in the corner and by tapping him.
    let hasFun: Bool
    /// Chosen once, so the line does not change while someone reads it.
    @State private var line = Int.random(in: 1...8)
    /// Now and then he uses the person's name.
    @State private var usesName = Int.random(in: 0..<4) == 0
    @Environment(SessionLog.self) private var log
    @Environment(ProfileKeeper.self) private var keeper
    @Environment(ItemKeeper<PlateSheet>.self) private var plates
    @Environment(ItemKeeper<MixSheet>.self) private var mixes
    @Environment(ProtocolDesk.self) private var desk

    var body: some View {
        let half = HalfDone.latest(plates: plates.items, mixes: mixes.items)
        let runs = desk.leftOff()
        let isFresh = half == nil && runs.isEmpty
        // The flask gives way first, so the start of a session and what was left half done both show.
        let isShort = room < 420
        VStack(spacing: isShort ? 18 : isFresh ? 28 : 20) {
            LogNotice()
            VStack(spacing: 14) {
                let flask = FlaskOfTheDay(flow: flow, height: isShort ? 64 : isFresh ? 150 : 96)
                if hasFun {
                    // VoiceOver has the button in the corner, so this one is not read out as well.
                    NavigationLink(value: HomePage.fun) { flask.contentShape(Rectangle()) }
                        .buttonStyle(PressStyle())
                        .accessibilityHidden(true)
                } else {
                    flask
                }
                Text(title).font(Look.title(.title2)).multilineTextAlignment(.center)
            }
            Button { log.start() } label: {
                Text(Copy.text("home.start"))
                    .font(.system(.title2, design: .rounded, weight: .bold))
                    .frame(maxWidth: .infinity, minHeight: isShort ? 72 : 88)
            }
            .buttonStyle(InkButtonStyle(isProminent: true))
            if !isFresh { WhereWasI(runs: runs, half: half) }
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
        .overlay(alignment: .topTrailing) { if hasFun { funDoor } }
        // The first thing they see after telling him.
        .onChange(of: keeper.profile.isAccount) { _, isAccount in if isAccount { usesName = true } }
    }

    private var funDoor: some View {
        NavigationLink(value: HomePage.fun) {
            Image(systemName: "party.popper")
                .font(.title2.weight(.semibold))
                .foregroundStyle(Look.accent)
                .frame(width: 48, height: 48)
                .contentShape(Rectangle())
        }
        .buttonStyle(PressStyle())
        .accessibilityLabel(Copy.text("extras.fun"))
    }

    private var title: String {
        guard usesName, let name = keeper.profile.callName else { return Copy.text("idle.title.\(line)") }
        return Copy.text("idle.title.named", name)
    }
}
