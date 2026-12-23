import SwiftUI

/// Above the tab bar during a session: what the microphone is doing, and one tap to mute it. What was
/// heard and read back shows here too, so nobody is moved away from the page they are on.
struct ListeningStrip: View {
    let flow: VoiceFlow
    /// Something new was said since this strip came up.
    let showsReply: Bool
    let clear: () -> Void

    private var state: EarState { EarState(flow) }

    var body: some View {
        VStack(spacing: 10) {
            reply
            if let bar = ConfirmBar(flow: flow) { bar }
            // One above the other when large text would break the words.
            ViewThatFits(in: .horizontal) {
                HStack(spacing: 12) { line; mute }
                VStack(alignment: .leading, spacing: 4) { line; mute }
            }
        }
        .padding(.horizontal, 20)
        .padding(.vertical, 8)
        .background(Look.page)
        .overlay(alignment: .top) { Look.ink.opacity(0.14).frame(height: 1.5) }
        .foregroundStyle(Look.ink)
        // It shares the screen with a whole page.
        .dynamicTypeSize(...DynamicTypeSize.accessibility1)
    }

    private var line: some View {
        Button { flow.tapTarget() } label: {
            Label(Copy.text("ear.\(state.rawValue)"), systemImage: state.symbol)
                .font(.subheadline.weight(.semibold))
                .frame(maxWidth: .infinity, minHeight: 44, alignment: .leading)
                .contentShape(Rectangle())
        }
        .buttonStyle(PressStyle())
        .accessibilityHint(flow.micTitle)
    }

    private var mute: some View {
        Button { flow.setMuted(!flow.isMuted) } label: {
            Text(Copy.text(flow.isMuted ? "ear.unmute" : "ear.mute")).frame(minWidth: 64)
        }
        .buttonStyle(InkButtonStyle())
        // It is there on every tab, so it takes no more of the page than it needs.
        .environment(\.atBench, false)
    }

    @ViewBuilder private var reply: some View {
        if case .listening(let heard) = flow.activity, !heard.isEmpty {
            Text(heard).font(.callout).lineLimit(3).frame(maxWidth: .infinity, alignment: .leading)
        } else if isOpen {
            ViewThatFits(in: .vertical) {
                PhaseView(flow: flow, figure: 0)
                // The bar shows for a moment, so nobody says yes without knowing there is more.
                ScrollView { PhaseView(flow: flow, figure: 0) }.scrollIndicatorsFlash(onAppear: true)
            }
            .frame(maxHeight: 220)
            if !flow.conversation.phase.needsAnswer {
                Button(Copy.text("home.clear"), action: clear).buttonStyle(InkButtonStyle())
            }
        }
    }

    /// A question always shows, wherever it was asked. Saying yes to something out of sight must not
    /// be possible.
    private var isOpen: Bool {
        flow.conversation.phase.needsAnswer || (showsReply && (flow.conversation.phase != .idle || flow.problem != nil))
    }
}

/// Shown once, before the first session turns the microphone on.
struct ListeningIntro: View {
    let answer: (SessionEar.Wish) -> Void

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 16) {
                Labware(kind: .flask, mood: .listening).frame(height: 110)
                Text(Copy.text("ear.intro.title")).font(Look.title()).accessibilityAddTraits(.isHeader)
                Text(Copy.text("ear.intro.body")).font(.title3)
                Text(Copy.text("ear.intro.private"))
                Text(Copy.text("ear.intro.screen")).foregroundStyle(Look.faintInk)
            }
            .frame(maxWidth: .infinity, alignment: .leading)
            .padding(24)
        }
        .safeAreaInset(edge: .bottom) {
            VStack(spacing: 12) {
                Button { answer(.yes) } label: { Text(Copy.text("ear.intro.yes")).frame(maxWidth: .infinity) }
                    .buttonStyle(InkButtonStyle(isProminent: true))
                Button(Copy.text("ear.intro.no")) { answer(.no) }.frame(minHeight: 44)
            }
            .font(.headline)
            .padding(.horizontal, 24)
            .padding(.vertical, 12)
            .footOfPage()
        }
        .background { PageBackground() }
        .foregroundStyle(Look.ink)
        .presentationBackground { PageBackground() }
        .presentationDetents([.large])
    }
}

/// The same choice in Settings, to change it later.
struct ListeningChoice: View {
    @AppStorage(SessionEar.Wish.key) private var wish = SessionEar.Wish.unasked

    var body: some View {
        Toggle(isOn: Binding(get: { wish == .yes }, set: { wish = $0 ? .yes : .no })) {
            VStack(alignment: .leading, spacing: 2) {
                Text(Copy.text("ear.choice"))
                Text(Copy.text("ear.choice.detail")).font(.subheadline).foregroundStyle(Look.faintInk)
            }
        }
        .tint(Look.accent)
        .sketchCard()
    }
}
