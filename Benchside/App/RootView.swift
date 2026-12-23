import AVFAudio
import Lexicon
import SwiftUI

enum AppTab: Int {
    case bench, timers, protocols, notebook, settings
}

/// The tabs. Bench comes first because it is the one used with gloves on.
struct RootView: View {
    let flow: VoiceFlow
    let voices: VoiceCatalog
    let board: TimerBoard
    let lexicon: LabLexicon
    let speaking: SpeakingUp
    let cues: TimerCues
    @AppStorage(PageStyle.key) private var style = PageStyle.system
    @AppStorage(LittleMovements.key) private var littleMovements = true
    @State private var tab = AppTab.bench
    /// The first page of the Bench tab, which has its own microphone and read-back.
    @State private var isBenchInFront = false
    @State private var showsReply = false
    @State private var isTalking = false
    @AppStorage(SessionEar.Wish.key) private var wish = SessionEar.Wish.unasked
    @State private var undo = UndoDesk()
    @Environment(SessionLog.self) private var log
    @Environment(ProtocolInbox.self) private var inbox
    @Environment(StepGuide.self) private var guide
    @Environment(\.scenePhase) private var scenePhase

    var body: some View {
        TabView(selection: $tab) {
            withStrip(BenchScreen(flow: flow, lexicon: lexicon, board: board, isInFront: $isBenchInFront) { tab = $0 })
                .tabItem { Label(Copy.text("tab.bench"), systemImage: "flask.fill") }
                .tag(AppTab.bench)
            withStrip(TimersView(board: board))
                .tabItem { Label(Copy.text("tab.timers"), systemImage: "timer") }
                .tag(AppTab.timers)
            withStrip(ProtocolsView())
                .tabItem { Label(Copy.text("tab.protocols"), systemImage: "list.clipboard.fill") }
                .tag(AppTab.protocols)
            withStrip(NotebookView(lexicon: lexicon))
                .tabItem { Label(Copy.text("tab.notebook"), systemImage: "book.closed.fill") }
                .tag(AppTab.notebook)
            withStrip(SettingsView(voices: voices, lexicon: lexicon) { tab = $0 })
                .tabItem { Label(Copy.text("tab.settings"), systemImage: "gearshape.fill") }
                .tag(AppTab.settings)
        }
        .tint(Look.accent)
        // "Start my miniprep" opens it from any screen that listens.
        .fullScreenCover(item: openedRun) { FollowView(id: $0.id) }
        .preferredColorScheme(style.colorScheme)
        // Inside the line below, so the first screens follow the Little movements switch too.
        .offersAccount()
        .opensOnShake(isAsking: (isBenchInFront || showsStrip) && (flow.isListening || flow.conversation.phase.needsAnswer))
        .environment(undo)
        .environment(\.lexicon, lexicon)
        .environment(\.littleMovements, littleMovements)
        .onReceive(NotificationCenter.default.publisher(for: AVSpeechSynthesizer.availableVoicesDidChangeNotification)) { _ in
            Task { await voices.refresh() }
        }
        .task { await voices.refresh() }
        .onOpenURL { url in Task { await inbox.receive(url) } }
        .task(id: inbox.waiting) { await showArrival() }
        .followsCalendars()
        .task { await flow.resumeAfterInterruptions() }
        .modifier(SpeakingUpHere(speaking: speaking, cues: cues))
        .modifier(ListeningEverywhere(flow: flow, board: board, isBenchInFront: isBenchInFront, showsReply: $showsReply, isTalking: $isTalking))
        // Timers go into the session's record from here, whichever screen they were started on.
        .onChange(of: board.timers) { old, new in log.follow(new, from: old) }
        .task(id: board.timers) { await followTimers() }
        #if DEBUG
        .task { await openForScreenshot() }
        #endif
        // A voice downloaded in Settings should be in use as soon as the app is back.
        .onChange(of: scenePhase) { _, phase in
            guard phase == .active else { return }
            board.refresh()
            Task { await voices.refresh() }
        }
    }

    /// Not over the steps of a protocol, which have a bar of their own.
    private var showsStrip: Bool {
        guard !isBenchInFront, flow.front != .steps else { return false }
        return isTalking || log.isInSession && wish == .yes && flow.isHandsFree
    }

    /// Below the page instead of over it, so it never covers the last row.
    private func withStrip(_ page: some View) -> some View {
        VStack(spacing: 0) {
            page.environment(\.talk, showsStrip ? nil : { talk() })
            if showsStrip {
                ListeningStrip(flow: flow, showsReply: showsReply) {
                    showsReply = false
                    flow.cancel()
                }
            }
        }
    }

    /// The read-back has to be on screen before the microphone opens.
    private func talk() {
        showsReply = false
        isTalking = true
        // Before `ListeningHere` appears, or that would start waiting for the name in its place.
        flow.isForOneExchange = !(log.isInSession && wish == .yes)
        flow.enter(.bench, handsFree: false)
        flow.tapTarget()
    }

    private var openedRun: Binding<RunLink?> {
        Binding(get: { guide.opening.map(RunLink.init) }, set: { guide.opening = $0?.id })
    }

    /// Writes down each timer as it runs out. It starts again whenever the timers change.
    private func followTimers() async {
        while !Task.isCancelled {
            log.follow(board.timers)
            let now = Date.now
            let ends = board.timers.runs.filter { $0.phase(at: now) == .running }.compactMap { $0.estimatedFinish(at: now) }
            guard let next = ends.min() else { return }
            try? await Task.sleep(for: .seconds(max(0, next.timeIntervalSince(now)) + 0.1))
        }
    }

    /// Shows a file from the share sheet once nothing covers the tabs. A sheet may hold something half
    /// typed, and iOS can't put a second one next to it.
    private func showArrival() async {
        guard let next = inbox.waiting.first else { return }
        // Right after a launch, the first screens may be on their way in.
        try? await Task.sleep(for: .seconds(0.5))
        if FrontScreen.isCovered, !Task.isCancelled {
            FrontScreen.say(
                Copy.text("protocol.file.waiting.title", next.name), Copy.text("protocol.file.waiting.body"),
                button: Copy.text("protocol.file.waiting.ok"))
        }
        while FrontScreen.isCovered, !Task.isCancelled { try? await Task.sleep(for: .seconds(0.4)) }
        guard !Task.isCancelled else { return }
        tab = .protocols
        inbox.showNext()
    }

    #if DEBUG
    /// Opens a set screen for screenshots, from launch arguments such as
    /// `-shot.phrase "how much 100x amp for 10 mL" -shot.yes 1 -page.style dark`.
    private func openForScreenshot() async {
        let defaults = UserDefaults.standard
        tab = AppTab(rawValue: defaults.integer(forKey: "shot.tab")) ?? .bench
        if defaults.bool(forKey: "shot.session") { log.start() }
        defaults.string(forKey: "shot.note").map { _ = log.addNote($0) }
        let minutes = defaults.double(forKey: "shot.timer")
        if minutes > 0 { _ = try? board.start(name: "digest", duration: TimeSpan(minutes, .minutes)) }
        guard let phrase = defaults.string(forKey: "shot.phrase") else { return }
        flow.submit(typed: phrase)
        guard defaults.bool(forKey: "shot.yes") else { return }
        try? await Task.sleep(for: .seconds(1))
        flow.confirm()
    }
    #endif
}
