import AVFAudio
import SwiftUI

/// Picks his voice from a few good ones. The full list stays in Settings.
struct VoiceStep: View {
    @State private var sample = VoiceSample()
    @Environment(VoiceCatalog.self) private var voices

    var body: some View {
        VStack(spacing: 18) {
            if voices.options.isEmpty {
                Text(Copy.text("voice.none")).sketchCard()
            } else {
                InkSheet(items: VoiceStep.shortlist(voices.options, chosen: voices.current?.id)) { voice in
                    HStack(spacing: 0) {
                        playButton(voice)
                        PickRow(title: voice.name, detail: place(voice), isPicked: voices.current?.id == voice.id) {
                            voices.chosenID = voice.id
                        }
                    }
                }
            }
            SpeaksUpChoice()
        }
        // The list can still be loading on a first launch.
        .task { if voices.options.isEmpty { await voices.refresh() } }
        .onDisappear { sample.stop() }
    }

    private func playButton(_ voice: VoiceOption) -> some View {
        let isPlaying = sample.playing == voice.id
        return Button { isPlaying ? sample.stop() : sample.play(voice.id) } label: {
            Image(systemName: isPlaying ? "stop.fill" : "play.fill")
                .font(.title3)
                .foregroundStyle(Look.accent)
                .frame(width: 60, height: 60)
                .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .accessibilityLabel(Copy.text(isPlaying ? "welcome.voice.stop" : "welcome.voice.play", voice.name))
    }

    private func place(_ voice: VoiceOption) -> String {
        Locale.current.localizedString(forIdentifier: voice.language) ?? voice.language
    }

    /// The first few, which the catalog has put best first. A voice that was already chosen is
    /// always among them, or it would look as if the choice was lost.
    static func shortlist(_ options: [VoiceOption], chosen: String?, count: Int = 4) -> [VoiceOption] {
        let best = Array(options.prefix(count))
        guard let own = options.first(where: { $0.id == chosen }), !best.contains(own) else { return best }
        return best.dropLast() + [own]
    }
}

/// Plays a voice without choosing it. The reader speaks in whatever its catalog has chosen, so this
/// one has a catalog of its own. A new kind of voice in the catalog then plays here too.
@MainActor @Observable private final class VoiceSample {
    private(set) var playing: String?
    @ObservationIgnored private let voices: VoiceCatalog
    @ObservationIgnored private let reader: SpeechReader
    @ObservationIgnored private var task: Task<Void, Never>?

    init() {
        // Its own file, so a sample never changes the saved choice.
        let voices = VoiceCatalog(defaults: UserDefaults(suiteName: "voice.sample") ?? UserDefaults())
        self.voices = voices
        reader = SpeechReader(voices: voices)
    }

    func play(_ id: String) {
        stop()
        playing = id
        task = Task {
            if voices.options.isEmpty { await voices.refresh() }
            guard !Task.isCancelled else { return }
            voices.chosenID = id
            // Without this a phone on silent would play nothing, which looks like a broken voice.
            let session = AVAudioSession.sharedInstance()
            try? session.setCategory(.playback, mode: .spokenAudio, options: .duckOthers)
            try? session.setActive(true)
            await reader.speak(Copy.text("voice.sample"))
            // Stopped, or another one has started. That one has the sound now.
            guard !Task.isCancelled else { return }
            finish()
        }
    }

    func stop() {
        guard playing != nil else { return }
        task?.cancel()
        reader.stop()
        finish()
    }

    private func finish() {
        task = nil
        playing = nil
        try? AVAudioSession.sharedInstance().setActive(false, options: .notifyOthersOnDeactivation)
    }
}
