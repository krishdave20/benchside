import AVFAudio
import Lexicon
import SwiftUI

/// The tabs. Bench comes first because it is the one used with gloves on.
struct RootView: View {
    let flow: VoiceFlow
    let voices: VoiceCatalog
    let board: TimerBoard
    let lexicon: LabLexicon
    @AppStorage(PageStyle.key) private var style = PageStyle.system
    @State private var tab = 0
    @Environment(\.scenePhase) private var scenePhase

    var body: some View {
        TabView(selection: $tab) {
            ListenView(flow: flow, lexicon: lexicon)
                .tabItem { Label(Copy.text("tab.bench"), systemImage: "flask.fill") }
                .tag(0)
            TimersView(board: board)
                .tabItem { Label(Copy.text("tab.timers"), systemImage: "timer") }
                .tag(1)
            EmptyPlace(name: "protocols", labware: .clipboard)
                .tabItem { Label(Copy.text("tab.protocols"), systemImage: "list.clipboard.fill") }
                .tag(2)
            EmptyPlace(name: "notebook", labware: .plate)
                .tabItem { Label(Copy.text("tab.notebook"), systemImage: "book.closed.fill") }
                .tag(3)
            SettingsView(voices: voices)
                .tabItem { Label(Copy.text("tab.settings"), systemImage: "gearshape.fill") }
                .tag(4)
        }
        .tint(Look.accent)
        .preferredColorScheme(style.colorScheme)
        .onReceive(NotificationCenter.default.publisher(for: AVSpeechSynthesizer.availableVoicesDidChangeNotification)) { _ in
            Task { await voices.refresh() }
        }
        .task { await voices.refresh() }
        .task { await flow.resumeAfterInterruptions() }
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

    #if DEBUG
    /// Opens a set screen for screenshots, from launch arguments such as
    /// `-shot.phrase "how much 100x amp for 10 mL" -shot.yes 1 -page.style dark`.
    private func openForScreenshot() async {
        let defaults = UserDefaults.standard
        tab = defaults.integer(forKey: "shot.tab")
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
