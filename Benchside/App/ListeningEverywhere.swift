import SwiftUI

/// Decides where the microphone may be open: on the Bench page, and on every tab during a session if
/// the person agreed to that.
struct ListeningEverywhere: ViewModifier {
    let flow: VoiceFlow
    let board: TimerBoard
    let isBenchInFront: Bool
    @Binding var showsReply: Bool
    /// Someone tapped the microphone on another tab.
    @Binding var isTalking: Bool
    @AppStorage(SessionEar.Wish.key) private var wish = SessionEar.Wish.unasked
    /// The mute has to be back before anything listens.
    @State private var isReady = false
    /// A session began without an answer, and something may still cover the tabs.
    @State private var hasToExplain = false
    @State private var isExplaining = false
    /// Until the explanation has closed, which is later than the answer.
    @State private var isAsking = false
    @State private var keptAwake = false
    @Environment(SessionLog.self) private var log
    @Environment(\.scenePhase) private var scenePhase

    private var ear: SessionEar { SessionEar(flow: flow) }

    func body(content: Content) -> some View {
        content
            // `ListeningHere` opens the microphone when its view appears and closes it when that goes.
            .background {
                if isReady, isTalking || mayWait {
                    Color.clear.modifier(ListeningHere(flow: flow, place: .bench)).accessibilityHidden(true)
                }
            }
            .onAppear {
                guard !isReady else { return }
                ear.restore(in: log.current?.id)
                isReady = true
            }
            .onChange(of: log.isInSession) { _, started in
                if started {
                    hasToExplain = ear.start() && !isForPictures
                } else {
                    hasToExplain = false
                    if !isAsking { isExplaining = false }
                    ear.end()
                }
            }
            .task(id: hasToExplain) {
                guard hasToExplain else { return }
                isExplaining = await ear.canExplain(isCovered: { FrontScreen.isCovered }, isInSession: { log.isInSession })
                hasToExplain = false
            }
            .onChange(of: isTalking && !mayWait) { _, isOnce in
                flow.isForOneExchange = isOnce
                if mayWait { flow.resumeWaiting() }
            }
            // While the explanation is up, `explained` does this once it has gone.
            .onChange(of: wish) { if !isAsking { ear.wishChanged(inSession: log.isInSession) } }
            .onChange(of: flow.isMuted) { ear.muteChanged(in: log.current?.id) }
            .onChange(of: flow.isHandsFree) { ear.handsFreeChanged() }
            // iOS asks for the microphone on a sheet of its own, so this one has to be gone first.
            .sheet(isPresented: $isExplaining, onDismiss: {
                isAsking = false
                if log.isInSession { ear.explained() }
            }) {
                ListeningIntro { answer in
                    ear.answer(answer)
                    isExplaining = false
                }
                .onAppear { isAsking = true }
            }
            .onChange(of: flow.conversation.phase) { _, phase in showsReply = !isBenchInFront && phase != .idle }
            .onChange(of: flow.problem) { _, problem in if problem != nil { showsReply = !isBenchInFront } }
            .onChange(of: isBenchInFront) { _, isInFront in if isInFront { showsReply = false } }
            // The microphone was opened for one exchange, so it closes with it.
            // It needs a moment to open, and until then it looks the same as closed.
            .task(id: isDoneTalking) {
                guard isDoneTalking else { return }
                try? await Task.sleep(for: .seconds(0.7))
                if !Task.isCancelled { isTalking = false }
            }
            .task(id: awakeKey) { await keepAwake() }
    }

    /// Where it may go on waiting for the name. Anywhere else a tap opens it for one exchange.
    private var mayWait: Bool { isBenchInFront || (log.isInSession && wish == .yes) }

    private var isDoneTalking: Bool {
        guard isTalking else { return false }
        if isBenchInFront { return true }
        return (flow.activity == .still || flow.activity == .waiting) && !showsReply && !flow.showsPermissionIntro
            && !flow.conversation.phase.needsAnswer
    }

    private var isForPictures: Bool {
        #if DEBUG
        UserDefaults.standard.bool(forKey: "shot.memory")
        #else
        false
        #endif
    }

    // MARK: The screen

    /// Everything after which `ListeningHere` may have changed the setting.
    private var awakeKey: [AnyHashable] {
        [log.isInSession, flow.isHandsFree, flow.activity == .still, isBenchInFront, scenePhase, wish]
    }

    /// The screen stays on for the whole session, also with the microphone off. A session that looks
    /// forgotten lets it go dark, so a phone left on a bench does not run flat.
    private func keepAwake() async {
        guard log.isInSession else {
            guard keptAwake else { return }
            keptAwake = false
            UIApplication.shared.isIdleTimerDisabled = flow.isHandsFree && flow.activity != .still
            return
        }
        keptAwake = true
        while !Task.isCancelled {
            UIApplication.shared.isIdleTimerDisabled = !log.looksForgotten(board.timers)
            try? await Task.sleep(for: .seconds(60))
        }
    }
}
