import AVFAudio
import SwiftUI

/// Never, headphones only, or all the time.
struct SpeaksUpChoice: View {
    @AppStorage(SpeaksUp.key) private var choice = SpeaksUp.never

    var body: some View {
        VStack(alignment: .leading, spacing: 10) {
            Text(Copy.text("speaksUp.title")).font(Look.title(.headline)).accessibilityAddTraits(.isHeader)
            Text(Copy.text("speaksUp.body")).font(.subheadline).foregroundStyle(Look.faintInk)
            VStack(spacing: 0) {
                ForEach(SpeaksUp.allCases, id: \.self) { option in
                    if option != SpeaksUp.allCases.first { Rectangle().fill(Look.ink.opacity(0.14)).frame(height: 1.5) }
                    PickRow(
                        title: Copy.text("speaksUp.\(option.rawValue)"),
                        detail: option == .headphones ? Copy.text("speaksUp.headphones.detail") : nil,
                        isPicked: choice == option
                    ) { choice = option }
                        // The rows bring their own margin, and the card has one already.
                        .padding(.horizontal, -20)
                }
            }
        }
        .sketchCard()
    }
}

/// Runs the check, and shows what he says with a button to stop him.
struct SpeakingUpHere: ViewModifier {
    let speaking: SpeakingUp
    let cues: TimerCues
    @AppStorage(SpeaksUp.key) private var choice = SpeaksUp.never
    @Environment(SessionLog.self) private var log
    @Environment(VoiceFlow.self) private var flow: VoiceFlow?
    @Environment(\.scenePhase) private var scenePhase
    @State private var left: Date?

    func body(content: Content) -> some View {
        content
            .overlay(alignment: .top) { SpeakingBanner(speaking: speaking).padding(.horizontal, 16) }
            .task(id: isChecking) {
                while isChecking, !Task.isCancelled {
                    await speaking.check()
                    try? await Task.sleep(for: .seconds(1))
                }
            }
            .task {
                let changes = NotificationCenter.default.notifications(named: AVAudioSession.routeChangeNotification).map { _ in () }
                for await _ in changes { speaking.soundMoved() }
            }
            .onChange(of: log.current?.id) { speaking.sessionChanged() }
            .onChange(of: scenePhase) { _, phase in
                if phase == .background {
                    left = .now
                    speaking.leave()
                }
                if phase == .active, let gone = left {
                    cues.cameBack(after: gone)
                    left = nil
                }
            }
            // Whoever talks to him is there.
            .onChange(of: flow?.isListening) { cues.lastSeen = .now }
    }

    private var isChecking: Bool { choice != .never && scenePhase == .active }
}

/// What he is saying, with a button to stop him.
struct SpeakingBanner: View {
    let speaking: SpeakingUp

    var body: some View {
        if let text = speaking.saying {
            HStack(alignment: .top, spacing: 12) {
                Text(text).font(.headline).frame(maxWidth: .infinity, alignment: .leading)
                Button(Copy.text("speaksUp.notNow")) { speaking.quiet() }.buttonStyle(InkButtonStyle())
            }
            .foregroundStyle(Look.ink)
            .sketchCard()
        }
    }
}
