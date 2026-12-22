import SwiftUI

/// The one oversized control in the app. The whole panel is the button.
struct ListenTarget: View {
    let flow: VoiceFlow

    var body: some View {
        Button { flow.tapTarget() } label: {
            ViewThatFits {
                VStack(spacing: 12) {
                    icon.font(.system(size: 56, weight: .semibold))
                    Text(title).font(.title2.weight(.semibold))
                }
                HStack(spacing: 12) {
                    icon.font(.title.weight(.semibold))
                    Text(title).font(.title3.weight(.semibold)).minimumScaleFactor(0.5)
                }
            }
            .padding(12)
            .frame(maxWidth: .infinity, maxHeight: .infinity)
            // The label is black or white, never tinted, so it can be read in bright light.
            .foregroundStyle(isListening ? Color.white : Color.primary)
            .background(isListening ? Color.accentColor : Color.accentColor.opacity(0.14))
            .clipShape(RoundedRectangle(cornerRadius: 28, style: .continuous))
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .accessibilityLabel(title)
    }

    private var icon: some View {
        Image(systemName: symbol)
            .foregroundStyle(isListening ? Color.white : Color.accentColor)
            .symbolEffect(.variableColor.iterative, isActive: isListening)
            .accessibilityHidden(true)
    }

    private var isListening: Bool {
        if case .listening = flow.activity { true } else { false }
    }

    private var symbol: String {
        switch flow.activity {
        case .still, .preparing: "mic.fill"
        case .listening: "waveform"
        case .speaking: "speaker.wave.2.fill"
        }
    }

    private var title: String {
        switch flow.activity {
        case .preparing: return Copy.text("listen.wait")
        case .listening: return Copy.text("listen.tapDone")
        case .speaking: return Copy.text("listen.speaking")
        case .still:
            switch flow.conversation.phase {
            case .proposed, .asking: return Copy.text("listen.tapAnswer")
            default: return Copy.text("listen.tap")
            }
        }
    }
}

/// Yes and No, with a line that shrinks while there is still time to object.
struct ConfirmBar: View {
    let flow: VoiceFlow
    let proposal: Conversation.Proposal

    var body: some View {
        VStack(spacing: 8) {
            Text(prompt)
                .font(.headline)
                .dynamicTypeSize(...DynamicTypeSize.accessibility1)
                .frame(maxWidth: .infinity, alignment: .leading)
            if let window = flow.window {
                ProgressView(timerInterval: window, countsDown: true) { EmptyView() } currentValueLabel: { EmptyView() }
                    .accessibilityHidden(true)
            }
            HStack(spacing: 12) {
                Button { flow.reject() } label: { label("confirm.no") }
                    .buttonStyle(.bordered)
                Button { flow.confirm() } label: { label("confirm.yes") }
                    .buttonStyle(.borderedProminent)
            }
            .buttonBorderShape(.roundedRectangle(radius: 20))
        }
    }

    private var prompt: String {
        if proposal.wasUnclear { return Copy.text("confirm.unclear") }
        if proposal.needsYes { return Copy.text("confirm.yesOrNo") }
        if case .still = flow.activity { return Copy.text("confirm.tapNo") }
        return Copy.text("confirm.sayNo")
    }

    private func label(_ key: String) -> some View {
        Text(Copy.text(key))
            .font(.title2.weight(.semibold))
            .frame(maxWidth: .infinity, minHeight: 72)
    }
}
