import SwiftUI

/// The one oversized control in the app. The whole panel is the button.
struct ListenTarget: View {
    let flow: VoiceFlow

    var body: some View {
        Button { flow.tapTarget() } label: {
            ViewThatFits {
                VStack(spacing: 12) {
                    flask.frame(minHeight: 84, maxHeight: 170)
                    label(.title2)
                }
                HStack(spacing: 12) {
                    flask.frame(maxHeight: 64)
                    label(.title3).minimumScaleFactor(0.5)
                }
            }
            .padding(12)
            .frame(maxWidth: .infinity, maxHeight: .infinity)
            .foregroundStyle(isListening ? Look.onAccent : Look.ink)
            .background(isListening ? Look.accent : Look.card, in: SketchBox(corner: 30))
            .overlay { SketchBox(corner: 30).stroke(Look.ink, lineWidth: Look.line + 0.5) }
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .accessibilityLabel(title)
    }

    private var icon: some View {
        Image(systemName: symbol)
            .foregroundStyle(isListening ? Look.onAccent : Look.accent)
            .symbolEffect(.variableColor.iterative, isActive: isListening)
            .accessibilityHidden(true)
    }

    private func label(_ style: Font.TextStyle) -> some View {
        HStack(spacing: 10) {
            icon
            Text(title)
        }
        .font(.system(style, design: .rounded, weight: .bold))
    }

    private var flask: some View {
        Labware(kind: .flask, mood: mood)
    }

    /// The flask shows the state too, but the words and the symbol say it on their own.
    private var mood: Labware.Mood {
        switch flow.activity {
        case .preparing: return .thinking
        case .listening: return .listening
        // Wide awake, so a glance across the bench shows that the microphone is on.
        case .waiting where !isWaitingForReply: return .listening
        case .speaking: return .talking
        case .still, .waiting:
            if flow.problem != nil { return .unsure }
            switch flow.conversation.phase {
            case .answered: return .happy
            case .asking, .refused: return .unsure
            case .proposed: return .thinking
            default: return .calm
            }
        }
    }

    private var isAsked: Bool {
        switch flow.conversation.phase {
        case .proposed, .asking, .suggested, .askingTime, .askingNote, .choosing, .thing: true
        default: false
        }
    }

    private var isWaitingForReply: Bool {
        switch flow.conversation.phase {
        case .proposed, .asking, .refused, .answered: true
        default: false
        }
    }

    private var isListening: Bool {
        if case .listening = flow.activity { true } else { false }
    }

    private var symbol: String {
        switch flow.activity {
        case .still, .preparing: "mic.fill"
        case .waiting: "ear.fill"
        case .listening: "waveform"
        case .speaking: "speaker.wave.2.fill"
        }
    }

    private var title: String {
        switch flow.activity {
        case .preparing: return Copy.text("listen.wait")
        case .listening: return Copy.text("listen.tapDone")
        case .speaking: return Copy.text("listen.speaking")
        case .waiting: return Copy.text(isAsked ? "handsFree.reply" : "handsFree.waiting")
        case .still:
            switch flow.conversation.phase {
            case .proposed, .asking, .suggested, .askingTime, .askingNote, .choosing, .thing: return Copy.text("listen.tapAnswer")
            default: return Copy.text("listen.tap")
            }
        }
    }
}

/// Yes and No, with a line that shrinks while there is still time to object.
extension ConfirmBar {
    /// Nil unless something is waiting for a yes.
    init?(flow: VoiceFlow) {
        switch flow.conversation.phase {
        case .proposed(let proposal): self.init(flow: flow, needsYes: proposal.needsYes, wasUnclear: proposal.wasUnclear)
        case .thing(.confirm(let proposal)): self.init(flow: flow, needsYes: true, wasUnclear: proposal.wasUnclear)
        case .suggested(let suggestion): self.init(flow: flow, needsYes: true, wasUnclear: suggestion.wasUnclear)
        default: return nil
        }
    }
}

struct ConfirmBar: View {
    let flow: VoiceFlow
    let needsYes: Bool
    let wasUnclear: Bool

    var body: some View {
        VStack(spacing: 8) {
            Text(prompt)
                .font(.headline)
                .dynamicTypeSize(...DynamicTypeSize.accessibility1)
                .frame(maxWidth: .infinity, alignment: .leading)
            if let window = flow.window {
                ProgressView(timerInterval: window, countsDown: true) { EmptyView() } currentValueLabel: { EmptyView() }
                    .tint(Look.accent)
                    .accessibilityHidden(true)
            }
            HStack(spacing: 12) {
                Button { flow.reject() } label: { label("confirm.no") }
                    .buttonStyle(InkButtonStyle())
                Button { flow.confirm() } label: { label("confirm.yes") }
                    .buttonStyle(InkButtonStyle(isProminent: true))
            }
        }
    }

    private var prompt: String {
        if wasUnclear { return Copy.text("confirm.unclear") }
        if needsYes { return Copy.text("confirm.yesOrNo") }
        if case .still = flow.activity { return Copy.text("confirm.tapNo") }
        return Copy.text("confirm.sayNo")
    }

    private func label(_ key: String) -> some View {
        Text(Copy.text(key))
            .font(.system(.title2, design: .rounded, weight: .bold))
            .frame(maxWidth: .infinity, minHeight: 72)
    }
}
