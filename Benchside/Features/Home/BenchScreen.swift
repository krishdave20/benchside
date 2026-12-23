import Lexicon
import SwiftUI

/// The Bench tab. It has two sides, one for each side of the lab door, and starting a session
/// moves between them. The bar at the bottom, for talking and typing, is the same on both.
struct BenchScreen: View {
    let flow: VoiceFlow
    let lexicon: LabLexicon
    let board: TimerBoard
    let open: (AppTab) -> Void
    @State private var path = NavigationPath()
    @State private var wrapUp: WrapUpView.Stage?
    @State private var isWriting = false
    /// The pinned bottle or note that is open.
    @State private var pinned: Pin?
    /// Numbers the results on this page, the way figures are numbered in a paper.
    @State private var figure = 0
    @AppStorage("voice.handsFree") private var wantsHandsFree = false
    /// So that ending a session turns off only what starting it turned on.
    @AppStorage("handsFreeFromSession") private var isFromSession = false
    @Environment(SessionLog.self) private var log
    @Environment(\.scenePhase) private var scenePhase
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    var body: some View {
        NavigationStack(path: $path) {
            screen
                .toolbar(.hidden, for: .navigationBar)
                .navigationTitle(Copy.text("tab.bench"))
                .homePages(lexicon: lexicon)
                .notebookPages()
                .navigationDestination(for: PinnedProtocol.self) { PinnedProtocolPage($0) }
                .pinSheets($pinned)
        }
        // Larger buttons during a session, here and on every page opened from here.
        .environment(\.atBench, log.isInSession)
        .sheet(item: $wrapUp) { stage in
            WrapUpView(stage: stage, timers: board.timers) { path.append(NotebookPage.session($0)) }
        }
        .sheet(isPresented: $isWriting) { NoteSheet() }
        #if DEBUG
        .task { await openForScreenshot() }
        #endif
    }

    #if DEBUG
    /// `-shot.sheet wrap`, `ended`, `note` or `record`, once `RootView` has set the rest up.
    private func openForScreenshot() async {
        guard let sheet = UserDefaults.standard.string(forKey: "shot.sheet") else { return }
        try? await Task.sleep(for: .seconds(1))
        switch sheet {
        case "wrap": wrapUp = .asking
        case "ended": wrapUp = log.end().map { .ended($0) }
        case "note": isWriting = true
        case "record": log.current.map { path.append(NotebookPage.session($0.id)) }
        default: break
        }
    }
    #endif

    private var screen: some View {
        VStack(spacing: 0) {
            ScrollView {
                VStack(spacing: 28) {
                    if !isQuiet {
                        PhaseView(flow: flow, figure: figure)
                        if isDone {
                            Button(Copy.text("home.clear")) { flow.cancel() }.buttonStyle(InkButtonStyle())
                        }
                    }
                    if showsHome { home }
                }
                .padding(20)
            }
            .scrollBounceBehavior(.basedOnSize)
            .scrollDismissesKeyboard(.interactively)
            // A half-hidden line is easy to miss, so the scroll bar shows itself each time.
            .scrollIndicatorsFlash(trigger: flow.conversation.phase)
            VStack(spacing: 12) {
                if let bar = ConfirmBar(flow: flow) { bar }
                BenchBar(flow: flow)
            }
            .padding(.horizontal, 16)
            .padding(.top, 8)
            // Clear of the tab bar, so a glove does not press both.
            .padding(.bottom, 28)
        }
        .foregroundStyle(Look.ink)
        .background { PageBackground() }
        .animation(reduceMotion ? nil : .snappy, value: log.isInSession)
        .sheet(isPresented: introIsShown) { PermissionIntro(flow: flow) }
        .modifier(ListeningHere(flow: flow, wantsHandsFree: $wantsHandsFree, scenePhase: scenePhase))
        .onChange(of: flow.conversation.phase) { _, phase in
            guard case .answered(let answer) = phase else { return }
            figure += 1
            log.add(.calculation(LoggedCalculation(answer.record, reagent: answer.request.reagent?.canonical)))
        }
        // At the bench Erlen listens for its name from the start. The ear button turns that off.
        .onChange(of: log.isInSession) { _, started in
            if started {
                isFromSession = !flow.isHandsFree
                flow.setHandsFree(true)
            } else if isFromSession {
                isFromSession = false
                flow.setHandsFree(false)
            }
        }
        .sensoryFeedback(.start, trigger: log.isInSession) { _, started in started }
    }

    @ViewBuilder private var home: some View {
        if log.isInSession {
            SessionHome(
                board: board, openTimers: { open(.timers) }, write: { isWriting = true },
                wrapUp: { wrapUp = $0 }, open: open, openTools: openTools)
                .transition(.opacity)
        } else {
            OutOfLabHome(flow: flow, open: open, openTools: openTools).transition(.opacity)
        }
    }

    private func openTools() { path.append(HomePage.tools) }

    private func open(_ pin: Pin) {
        switch pin {
        case .savedProtocol(let id): path.append(PinnedProtocol(id: id))
        case .calculator(let calculator): path.append(CalculatorPage.one(calculator))
        case .bottle, .note: pinned = pin
        }
    }

    // MARK: What shows

    /// Nothing has been said, so the home has the screen to itself.
    private var isQuiet: Bool {
        guard flow.problem == nil, flow.conversation.phase == .idle else { return false }
        if case .listening = flow.activity { return false }
        return true
    }

    /// Nothing more will come of what is on screen, so it can be put away.
    private var isDone: Bool {
        guard flow.activity == .still || flow.activity == .waiting else { return false }
        return switch flow.conversation.phase {
        case .answered, .notice, .notAvailable, .refused, .done: true
        case .idle, .proposed, .asking, .suggested, .askingTime, .askingNote, .thing, .ready: false
        }
    }

    /// Out of the way while something is being read back or asked. Hands-free adds a way to use
    /// the app and takes none away, so there the buttons stay, under whatever is going on.
    private var showsHome: Bool {
        if flow.isHandsFree { return true }
        guard flow.activity == .still || flow.activity == .waiting else { return false }
        return switch flow.conversation.phase {
        case .idle, .answered, .notice, .notAvailable, .ready, .done: true
        case .proposed, .asking, .suggested, .askingTime, .askingNote, .thing, .refused: false
        }
    }

    private var introIsShown: Binding<Bool> {
        Binding(get: { flow.showsPermissionIntro }, set: { if !$0 { flow.declinePermissionIntro() } })
    }
}

/// When the microphone may be on: only while this screen is in front.
///
/// Listening on every tab during a session replaces this. It needs the same three things, one
/// level up in `RootView`, with `SessionLog.isInSession` to turn it on.
private struct ListeningHere: ViewModifier {
    let flow: VoiceFlow
    @Binding var wantsHandsFree: Bool
    let scenePhase: ScenePhase

    func body(content: Content) -> some View {
        content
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
            .sensoryFeedback(trigger: flow.activity) { old, new in
                if case .listening = new { if case .listening = old { nil } else { .start } } else { nil }
            }
            .sensoryFeedback(trigger: flow.conversation.phase) { _, new in
                switch new {
                case .answered, .done: .success
                case .asking, .suggested, .askingTime, .askingNote, .thing, .refused: .warning
                default: nil
                }
            }
    }
}
