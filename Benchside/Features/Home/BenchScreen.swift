import Lexicon
import SwiftUI

/// The Bench tab. It has two sides, one for each side of the lab door, and starting a session
/// moves between them. The bar at the bottom, for talking and typing, is the same on both.
struct BenchScreen: View {
    let flow: VoiceFlow
    let lexicon: LabLexicon
    let board: TimerBoard
    /// Whether this page itself shows, and not another tab or a page opened from here.
    var isInFront: Binding<Bool> = .constant(true)
    var extras = Extras.shared
    let open: (AppTab) -> Void
    @State private var path = NavigationPath()
    @State private var wrapUp: WrapUpView.Stage?
    @State private var isWriting = false
    @State private var isReminding = false
    /// Where a loose end leads, once the wrap-up has closed.
    @State private var looseEnd: WrapUpView.Way?
    /// The pinned bottle or note that is open.
    @State private var pinned: Pin?
    /// Numbers the results on this page, the way figures are numbered in a paper.
    @State private var figure = 0
    /// How much of the page shows above the bar. A guess until it has been laid out.
    @State private var room: CGFloat = 550
    @Environment(SessionLog.self) private var log
    @Environment(ProtocolDesk.self) private var desk
    @Environment(StepGuide.self) private var guide
    // Missing in previews, where no alert can be tapped.
    @Environment(AlertDoor.self) private var door: AlertDoor?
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
        // iOS can't open the next screen until this one has gone.
        .sheet(item: $wrapUp, onDismiss: followLooseEnd) { stage in
            WrapUpView(stage: stage, timers: board.timers) { looseEnd = $0 }
        }
        .sheet(isPresented: $isWriting) { GlovePad() }
        .sheet(isPresented: $isReminding) { ReminderSheet() }
        // `initial`, because the tap may be what started the app.
        .onChange(of: door?.onBench, initial: true) { _, tap in
            guard let tap else { return }
            if tap == .thaw { path = NavigationPath([HomePage.plan]) } else { isReminding = true }
            door?.onBench = nil
        }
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

    private func followLooseEnd() {
        switch looseEnd {
        case .record(let id): path.append(NotebookPage.session(id))
        case .run(let id): guide.opening = id
        case .timer(let id):
            if let item = desk.step(with: id)?.item { guide.opening = item.id } else { open(.timers) }
        case .page(let page): path.append(page)
        case nil: break
        }
        looseEnd = nil
    }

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
            .onGeometryChange(for: CGFloat.self) { $0.size.height } action: { room = $0 }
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
        .onAppear { isInFront.wrappedValue = true }
        .onDisappear { isInFront.wrappedValue = false }
        .onChange(of: flow.conversation.phase) { _, phase in
            if case .answered = phase { figure += 1 }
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
            OutOfLabHome(flow: flow, room: room, open: open, openTools: openTools, hasFun: !extras.shown(in: .fun).isEmpty).transition(.opacity)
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
        case .idle, .proposed, .asking, .suggested, .askingTime, .askingNote, .choosing, .thing, .ready: false
        }
    }

    /// Out of the way while something is being read back or asked. Hands-free adds a way to use
    /// the app and takes none away, so there the buttons stay, under whatever is going on.
    private var showsHome: Bool {
        if flow.isHandsFree { return true }
        guard flow.activity == .still || flow.activity == .waiting else { return false }
        return switch flow.conversation.phase {
        case .idle, .answered, .notice, .notAvailable, .ready, .done: true
        case .proposed, .asking, .suggested, .askingTime, .askingNote, .choosing, .thing, .refused: false
        }
    }
}
