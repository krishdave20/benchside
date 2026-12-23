import SwiftUI

/// Decides where the microphone may be open: on the Bench page, and on every tab during a session if
/// the person agreed to that.
struct ListeningEverywhere: ViewModifier {
    let flow: VoiceFlow
    let board: TimerBoard
    let isBenchInFront: Bool
    @Binding var showsReply: Bool
    @AppStorage(SessionEar.Wish.key) private var wish = SessionEar.Wish.unasked
    /// The mute has to be back before anything listens.
    @State private var isReady = false
    @State private var isExplaining = false
    @State private var keptAwake = false
    @Environment(SessionLog.self) private var log
    @Environment(\.scenePhase) private var scenePhase

    private var ear: SessionEar { SessionEar(flow: flow) }

    func body(content: Content) -> some View {
        content
            // `ListeningHere` opens the microphone when its view appears and closes it when that goes.
            .background {
                if isReady, isBenchInFront || (log.isInSession && wish == .yes) {
                    Color.clear.modifier(ListeningHere(flow: flow, place: .bench)).accessibilityHidden(true)
                }
            }
            .onAppear {
                guard !isReady else { return }
                ear.restore(in: log.current?.id)
                isReady = true
            }
            .onChange(of: log.isInSession) { _, started in
                if started { isExplaining = ear.start() && !isForPictures } else { ear.end() }
            }
            .onChange(of: flow.isMuted) { ear.muteChanged(in: log.current?.id) }
            .onChange(of: flow.isHandsFree) { ear.handsFreeChanged() }
            // iOS asks for the microphone on a sheet of its own, so this one has to be gone first.
            .sheet(isPresented: $isExplaining, onDismiss: { ear.explained() }) {
                ListeningIntro { answer in
                    ear.answer(answer)
                    isExplaining = false
                }
            }
            .onChange(of: flow.conversation.phase) { _, phase in showsReply = !isBenchInFront && phase != .idle }
            .onChange(of: flow.problem) { _, problem in if problem != nil { showsReply = !isBenchInFront } }
            .onChange(of: isBenchInFront) { _, isInFront in if isInFront { showsReply = false } }
            .task(id: awakeKey) { await keepAwake() }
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
