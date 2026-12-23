import SwiftUI

/// Put this on each screen that shows what was heard and read back. The microphone may be on only
/// while one of them is in front.
struct ListeningHere: ViewModifier {
    let flow: VoiceFlow
    let place: VoiceFlow.Place
    @AppStorage("voice.handsFree") private var wantsHandsFree = false
    @Environment(\.scenePhase) private var scenePhase

    private var isInFront: Bool { flow.front == place }

    func body(content: Content) -> some View {
        content
            .sheet(isPresented: introIsShown) { PermissionIntro(flow: flow) }
            .onChange(of: scenePhase) { _, phase in
                guard isInFront else { return }
                // `.inactive` also happens under a permission prompt, so only the background counts.
                if phase == .background { flow.leaveScreen() }
                if phase == .active { flow.returnToScreen(handsFree: wantsHandsFree) }
            }
            // A screen without the read-back hides it, so nothing may go ahead there either.
            .onDisappear {
                flow.leave(place)
                if flow.isAway { UIApplication.shared.isIdleTimerDisabled = false }
            }
            .onAppear { flow.enter(place, handsFree: wantsHandsFree) }
            .onChange(of: flow.isHandsFree) { _, isOn in wantsHandsFree = isOn }
            // A locked phone hears nothing. Once the microphone is off, the screen may sleep again.
            .onChange(of: flow.isHandsFree && flow.activity != .still, initial: true) { _, staysOn in
                UIApplication.shared.isIdleTimerDisabled = staysOn
            }
            .sensoryFeedback(trigger: flow.activity) { old, new in
                guard isInFront, case .listening = new else { return nil }
                if case .listening = old { return nil }
                return .start
            }
            .sensoryFeedback(trigger: flow.conversation.phase) { _, new in
                guard isInFront else { return nil }
                switch new {
                case .answered, .done: return .success
                case .asking, .suggested, .askingTime, .askingNote, .thing, .refused: return .warning
                default: return nil
                }
            }
    }

    private var introIsShown: Binding<Bool> {
        Binding(
            get: { flow.showsPermissionIntro && isInFront },
            set: { if !$0, isInFront { flow.declinePermissionIntro() } })
    }
}
