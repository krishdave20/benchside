import SwiftUI

extension View {
    /// Adds the voice to the screen that follows a run. The buttons there stay as they are.
    func stepsByVoice(_ run: UUID) -> some View { modifier(StepsByVoice(run: run)) }
}

private struct StepsByVoice: ViewModifier {
    let run: UUID
    // Missing in previews, where the screen then works by touch alone.
    @Environment(VoiceFlow.self) private var flow: VoiceFlow?
    @Environment(StepGuide.self) private var guide: StepGuide?

    func body(content: Content) -> some View {
        if let flow, let guide {
            VStack(spacing: 0) {
                content
                StepVoiceBar(flow: flow)
            }
            .modifier(ListeningHere(flow: flow, place: .steps))
            .onAppear { guide.appear(run) }
            .onDisappear { guide.disappear(run) }
        } else {
            content
        }
    }
}

/// Smaller than the bar on the Bench tab, because the step needs the room.
private struct StepVoiceBar: View {
    let flow: VoiceFlow
    @Environment(SpeakingUp.self) private var speaking: SpeakingUp?

    var body: some View {
        VStack(spacing: 10) {
            // This screen covers the banner on the tabs.
            if let speaking { SpeakingBanner(speaking: speaking) }
            reply
            if let bar = ConfirmBar(flow: flow) { bar }
            HStack(spacing: 12) {
                ear
                mic
            }
        }
        .padding(.horizontal, 20)
        .padding(.vertical, 10)
        .frame(maxWidth: .infinity)
        .background(Look.page)
        .foregroundStyle(Look.ink)
        .dynamicTypeSize(...DynamicTypeSize.accessibility1)
    }

    @ViewBuilder private var reply: some View {
        if case .listening(let heard) = flow.activity, !heard.isEmpty {
            line(heard)
        } else if case .done(let reply) = flow.conversation.phase {
            line(reply.text)
        } else if flow.conversation.phase != .idle || flow.problem != nil {
            ViewThatFits(in: .vertical) {
                PhaseView(flow: flow, figure: 0)
                ScrollView { PhaseView(flow: flow, figure: 0) }
            }
            .frame(maxHeight: 220)
        }
    }

    /// The step itself is right above, so this does not need to be large.
    private func line(_ text: String) -> some View {
        Text(text).font(.callout).lineLimit(3).frame(maxWidth: .infinity, alignment: .leading)
    }

    private var mic: some View {
        Button { flow.tapTarget() } label: {
            Label(flow.micTitle, systemImage: flow.micSymbol).frame(maxWidth: .infinity, minHeight: 44)
        }
        .buttonStyle(InkButtonStyle(isProminent: flow.isListening))
    }

    private var ear: some View {
        Button { flow.setHandsFree(!flow.isHandsFree) } label: {
            Image(systemName: flow.isHandsFree ? "ear.fill" : "ear").frame(minWidth: 44, minHeight: 44)
        }
        .buttonStyle(InkButtonStyle())
        .accessibilityLabel(Copy.text("bar.wakeName"))
        .accessibilityValue(Copy.text(flow.isHandsFree ? "bar.on" : "bar.off"))
        .accessibilityAddTraits(.isToggle)
    }
}
