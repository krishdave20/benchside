import Lexicon
import SwiftUI

/// The main screen. What was understood is on top, and the thing to press is at the bottom,
/// where a gloved thumb can reach it.
struct ListenView: View {
    let flow: VoiceFlow
    let lexicon: LabLexicon
    @Environment(\.scenePhase) private var scenePhase
    @Environment(\.dynamicTypeSize) private var typeSize
    /// Numbers the results on this page, the way figures are numbered in a paper.
    @State private var figure = 0
    @AppStorage("voice.handsFree") private var wantsHandsFree = false

    var body: some View {
        NavigationStack {
            bench
                .toolbar(.hidden, for: .navigationBar)
                .navigationTitle(Copy.text("tab.bench"))
                .calculatorPages(lexicon: lexicon)
        }
    }

    private var bench: some View {
        // The type can be large and the phone small, so the target takes a share of the height
        // and the rest scrolls.
        GeometryReader { screen in
            VStack(spacing: 0) {
                ScrollView {
                    VStack(spacing: 24) {
                        PhaseView(flow: flow, figure: figure)
                        if showsCalculators {
                            HandsFreeSwitch(flow: flow).sketchCard()
                            CalculatorShelf()
                        }
                    }
                    .padding(20)
                }
                .scrollBounceBehavior(.basedOnSize)
                // A half-hidden line is easy to miss, so the scroll bar shows itself each time.
                .scrollIndicatorsFlash(trigger: flow.conversation.phase)
                VStack(spacing: 12) {
                    if let bar = ConfirmBar(flow: flow) { bar }
                    ListenTarget(flow: flow)
                        .frame(height: targetHeight(in: screen.size.height))
                    // With very large text the numbers need the space. Yes and No still work.
                    if !(isProposed && typeSize.isAccessibilitySize) { TypedEntry(flow: flow) }
                }
                .padding(.horizontal, 16)
                .padding(.bottom, 8)
            }
        }
        .background { PageBackground() }
        .sheet(isPresented: introIsShown) { PermissionIntro(flow: flow) }
        .onChange(of: scenePhase) { _, phase in
            // `.inactive` also happens under a permission prompt, so only the background counts.
            if phase == .background { flow.leaveScreen() }
            if phase == .active { flow.returnToScreen(handsFree: wantsHandsFree) }
        }
        // Another tab hides the read-back, so nothing may go ahead there either.
        .onDisappear {
            flow.leaveScreen()
            UIApplication.shared.isIdleTimerDisabled = false
        }
        .onAppear { flow.returnToScreen(handsFree: wantsHandsFree) }
        .onChange(of: flow.isHandsFree) { _, isOn in wantsHandsFree = isOn }
        // A locked phone hears nothing. Once the microphone is off, the screen may sleep again.
        .onChange(of: flow.isHandsFree && flow.activity != .still, initial: true) { _, staysOn in
            UIApplication.shared.isIdleTimerDisabled = staysOn
        }
        .onChange(of: flow.conversation.phase) { _, phase in
            if case .answered = phase { figure += 1 }
        }
        .buzzes(trigger: flow.activity) { old, new in
            if case .listening = new { if case .listening = old { nil } else { .start } } else { nil }
        }
        .buzzes(trigger: flow.conversation.phase) { _, new in
            switch new {
            case .answered, .done: .success
            case .asking, .suggested, .askingTime, .askingNote, .choosing, .thing, .refused: .warning
            default: nil
            }
        }
    }

    private func targetHeight(in height: CGFloat) -> CGFloat {
        if isProposed { return max(72, height * (typeSize.isAccessibilitySize ? 0.1 : 0.13)) }
        // Wide enough for a glove, but the calculators get most of the screen. Talking is one
        // way to use the app, not the main one.
        return max(96, height * 0.17)
    }

    /// Out of the way while something is being read back or asked. Hands-free adds a way to use
    /// the app and takes none away, so there the buttons stay, under whatever is going on.
    private var showsCalculators: Bool {
        if flow.isHandsFree { return true }
        guard flow.activity == .still || flow.activity == .waiting else { return false }
        return switch flow.conversation.phase {
        case .idle, .answered, .notice, .notAvailable, .ready, .done: true
        case .proposed, .asking, .suggested, .askingTime, .askingNote, .choosing, .thing, .refused: false
        }
    }

    private var isProposed: Bool {
        if case .proposed = flow.conversation.phase { true } else { false }
    }

    private var introIsShown: Binding<Bool> {
        Binding(get: { flow.showsPermissionIntro }, set: { if !$0 { flow.declinePermissionIntro() } })
    }
}
