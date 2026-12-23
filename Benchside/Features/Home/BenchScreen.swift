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
    /// So that ending a session turns off only what starting it turned on.
    @AppStorage("handsFreeFromSession") private var isFromSession = false
    @Environment(SessionLog.self) private var log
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
        .sheet(isPresented: $isWriting) { GlovePad() }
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

    private static let fade: CGFloat = 28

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
                .padding(.horizontal, 20)
                .padding(.top, 12)
                // Room to scroll the last thing clear of the fade.
                .padding(.bottom, Self.fade)
            }
            .mask { FadingFoot(height: Self.fade) }
            .scrollBounceBehavior(.basedOnSize)
            .scrollDismissesKeyboard(.interactively)
            // A half-hidden line is easy to miss, so the scroll bar shows itself each time.
            .scrollIndicatorsFlash(trigger: flow.conversation.phase)
            VStack(spacing: 12) {
                if let bar = ConfirmBar(flow: flow) { bar }
                BenchBar(flow: flow)
            }
            .padding(.horizontal, 16)
            .padding(.top, 2)
            // Clear of the tab bar, so a glove does not press both.
            .padding(.bottom, 28)
        }
        .foregroundStyle(Look.ink)
        .background { PageBackground() }
        .animation(reduceMotion ? nil : .snappy, value: log.isInSession)
        .modifier(ListeningHere(flow: flow, place: .bench))
        .onChange(of: flow.conversation.phase) { _, phase in
            if case .answered = phase { figure += 1 }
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
        .buzzes(.start, trigger: log.isInSession) { _, started in started }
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
}
