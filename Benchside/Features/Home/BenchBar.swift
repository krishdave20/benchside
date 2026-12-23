import SwiftUI

/// Talk, type or go hands-free. One bar at the bottom of both sides of the Bench tab.
struct BenchBar: View {
    let flow: VoiceFlow
    @State private var isTyping = false
    @Environment(\.atBench) private var atBench

    /// The height of the mic. The side buttons center on it, so all three labels share a line.
    private var row: CGFloat { atBench ? 100 : 84 }

    var body: some View {
        VStack(spacing: 16) {
            if isTyping { TypeField(flow: flow) { isTyping = false } }
            HStack(alignment: .top, spacing: 8) {
                side(
                    "bar.type", symbol: isTyping ? "keyboard.chevron.compact.down" : "keyboard",
                    caption: Copy.text("bar.type"), isOn: isTyping
                ) { isTyping.toggle() }
                mic
                side(
                    "bar.wakeName", symbol: flow.isHandsFree ? "ear.fill" : "ear",
                    caption: Copy.text("bar.handsFree", handsFree), isOn: flow.isHandsFree && !flow.isMuted
                ) {
                    // Muted on another tab: the first tap here takes that back.
                    if flow.isMuted { flow.setMuted(false) } else { flow.setHandsFree(!flow.isHandsFree) }
                }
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
        if flow.isMuted { return Copy.text("bar.muted") }
        return Copy.text(flow.activity == .still ? "bar.paused" : "bar.on")
    }

    private var mic: some View {
        Button { flow.tapTarget() } label: {
            MicFace(symbol: flow.micSymbol, title: flow.micTitle, isListening: flow.isListening, size: row)
        }
        .buttonStyle(PressStyle())
        .accessibilityLabel(flow.micTitle)
    }

    private func side(
        _ label: String, symbol: String, caption: String, isOn: Bool, action: @escaping () -> Void
    ) -> some View {
        Button(action: action) { BarFace(symbol: symbol, title: caption, isOn: isOn, row: row) }
        .buttonStyle(PressStyle())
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
            .inkField(isFocused: isFocused)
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
        case .proposed, .asking, .suggested, .askingTime, .askingNote, .choosing, .thing: true
        default: false
        }
    }

    var micSymbol: String {
        switch activity {
        case .still, .preparing: "mic.fill"
        case .waiting: "ear.fill"
        case .listening: "waveform"
        case .speaking: "speaker.wave.2.fill"
        }
    }

    var micTitle: String {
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
