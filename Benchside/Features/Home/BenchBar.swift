import SwiftUI

/// Talk, type or go hands-free. One bar at the bottom of both sides of the Bench tab.
struct BenchBar: View {
    let flow: VoiceFlow
    @State private var isTyping = false
    @Environment(\.atBench) private var atBench

    var body: some View {
        VStack(spacing: 12) {
            if isTyping { TypeField(flow: flow) { isTyping = false } }
            HStack(alignment: .center, spacing: 8) {
                side(
                    "bar.type", symbol: isTyping ? "keyboard.chevron.compact.down" : "keyboard",
                    caption: Copy.text("bar.type"), isOn: isTyping
                ) { isTyping.toggle() }
                mic
                side(
                    "handsFree.title", symbol: flow.isHandsFree ? "ear.fill" : "ear",
                    caption: Copy.text("bar.handsFree", handsFree), isOn: flow.isHandsFree
                ) { flow.setHandsFree(!flow.isHandsFree) }
                .accessibilityValue(handsFree)
                .accessibilityAddTraits(.isToggle)
            }
        }
        // The bar keeps its place at the largest sizes. VoiceOver and the long press still help.
        .dynamicTypeSize(...DynamicTypeSize.accessibility1)
    }

    /// "On" only while that is true.
    private var handsFree: String {
        guard flow.isHandsFree else { return Copy.text("bar.off") }
        return Copy.text(flow.activity == .still ? "bar.paused" : "bar.on")
    }

    private var mic: some View {
        let size: CGFloat = atBench ? 92 : 72
        return Button { flow.tapTarget() } label: {
            VStack(spacing: 6) {
                Image(systemName: flow.micSymbol)
                    .font(.system(size: size * 0.42, weight: .semibold))
                    .symbolEffect(.variableColor.iterative, isActive: flow.isListening)
                    .foregroundStyle(flow.isListening ? Look.onAccent : Look.accent)
                    .frame(width: size, height: size)
                    .background(flow.isListening ? Look.accent : Look.card, in: Circle())
                    .overlay { Circle().stroke(Look.ink, lineWidth: Look.line) }
                Text(flow.micTitle)
                    .font(.system(.subheadline, design: .rounded, weight: .bold))
                    .multilineTextAlignment(.center)
            }
            .frame(maxWidth: .infinity)
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .accessibilityLabel(flow.micTitle)
    }

    private func side(
        _ label: String, symbol: String, caption: String, isOn: Bool, action: @escaping () -> Void
    ) -> some View {
        Button(action: action) {
            VStack(spacing: 4) {
                Image(systemName: symbol)
                    .font(.title3)
                    .foregroundStyle(isOn ? Look.onAccent : Look.ink)
                    .frame(width: 48, height: 40)
                    .background(isOn ? Look.accent : .clear, in: Capsule())
                Text(caption).font(.caption.weight(.semibold)).multilineTextAlignment(.center)
            }
            .frame(width: 88)
            .frame(minHeight: 64)
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .accessibilityLabel(Copy.text(label))
        .accessibilityShowsLargeContentViewer { Label(caption, systemImage: symbol) }
    }
}

/// The same commands by keyboard, for a quiet room or a phone that cannot listen.
private struct TypeField: View {
    let flow: VoiceFlow
    let close: () -> Void
    @State private var text = ""
    @FocusState private var isFocused: Bool

    var body: some View {
        TextField("", text: $text, prompt: Text(Copy.text("bar.type.prompt")).foregroundStyle(Look.faintInk))
            .padding(.horizontal, 16)
            .frame(minHeight: 52)
            .background(Look.card, in: SketchBox(corner: 14))
            .overlay { SketchBox(corner: 14).stroke(Look.ink, lineWidth: 1.5) }
            .submitLabel(.send)
            .textInputAutocapitalization(.never)
            // Autocorrect turns "amp" and "kan" into ordinary words.
            .autocorrectionDisabled()
            .focused($isFocused)
            .accessibilityLabel(Copy.text("listen.type.label"))
            .onSubmit {
                flow.submit(typed: text)
                close()
            }
            .onAppear {
                isFocused = true
                // Typing takes longer than the time to object, so it stops the clock.
                flow.typingStarted()
            }
    }
}

/// What the microphone is doing, in words, as a symbol and on the flask's face.
extension VoiceFlow {
    var isListening: Bool { if case .listening = activity { true } else { false } }

    fileprivate var isAsked: Bool {
        switch conversation.phase {
        case .proposed, .asking: true
        default: false
        }
    }

    fileprivate var micSymbol: String {
        switch activity {
        case .still, .preparing: "mic.fill"
        case .waiting: "ear.fill"
        case .listening: "waveform"
        case .speaking: "speaker.wave.2.fill"
        }
    }

    fileprivate var micTitle: String {
        switch activity {
        case .preparing: Copy.text("listen.wait")
        case .listening: Copy.text("listen.tapDone")
        case .speaking: Copy.text("listen.speaking")
        case .waiting: Copy.text(isAsked ? "handsFree.reply" : "handsFree.waiting")
        case .still: Copy.text(isAsked ? "listen.tapAnswer" : "listen.tap")
        }
    }

    var mood: Labware.Mood {
        switch activity {
        case .preparing: .thinking
        case .listening, .waiting: .listening
        case .speaking: .talking
        case .still: problem == nil ? .calm : .unsure
        }
    }
}
