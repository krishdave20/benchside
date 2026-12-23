import AVFAudio
import SwiftUI

/// Picks the voice. Tapping a row chooses it and plays a line in it.
struct VoicePicker: View {
    let voices: VoiceCatalog
    @State private var reader: SpeechReader
    @State private var preview: Task<Void, Never>?
    @Environment(VoiceFlow.self) private var flow: VoiceFlow?

    init(voices: VoiceCatalog) {
        self.voices = voices
        _reader = State(initialValue: SpeechReader(voices: voices))
    }

    var body: some View {
        SettingsScroll(title: "settings.voice") {
            ListeningChoice()
            SpeaksUpChoice()
            if let flow {
                NavigationLink { ReadAloudPage(flow: flow) } label: {
                    SettingsText(title: Copy.text("reading.title"), text: Copy.text("reading.link.body")).contentShape(Rectangle())
                }
                .sketchCard()
            }
            if voices.options.isEmpty {
                Text(Copy.text("voice.none")).sketchCard()
            } else {
                if voices.hasOnlyBasicVoices { basicOnly }
                // The first row has no voice of its own: it means the best one there is.
                if voices.naturalOptions.isEmpty {
                    sheet([nil] + voices.phoneOptions)
                } else {
                    sheet([nil] + voices.naturalOptions)
                    SettingsSection(title: "voice.phone") { sheet(voices.phoneOptions) }
                }
                if voices.naturalOptions.isEmpty, !voices.hasOnlyBasicVoices {
                    SettingsSection(title: "voice.more") { Text(Copy.text("voice.steps")).sketchCard() }
                }
            }
        }
        .task { await voices.refresh() }
        // The samples use the sound, so nothing may listen while this page is open.
        .onAppear { flow?.setHeld(true) }
        .onDisappear {
            stop()
            flow?.setHeld(false)
        }
    }

    private struct Choice: Identifiable {
        let voice: VoiceOption?
        var id: String { voice?.id ?? "" }
    }

    private func sheet(_ options: [VoiceOption?]) -> some View {
        InkSheet(items: options.map { Choice(voice: $0) }, hasIcon: false) { row($0.voice) }
    }

    private var basicOnly: some View {
        VStack(alignment: .leading, spacing: 14) {
            HStack(alignment: .top, spacing: 14) {
                Labware(kind: .tube, mood: .unsure).frame(height: 76)
                VStack(alignment: .leading, spacing: 6) {
                    Text(Copy.text("voice.basicOnly.title")).font(Look.title(.headline))
                    Text(Copy.text("voice.basicOnly.body"))
                }
            }
            Text(Copy.text("voice.steps"))
        }
        .sketchCard()
    }

    private func row(_ voice: VoiceOption?) -> some View {
        ChoiceRow(isChosen: voices.chosenID == voice?.id) {
            voices.chosenID = voice?.id
            play()
        } label: {
            VStack(alignment: .leading, spacing: 2) {
                Text(voice?.name ?? Copy.text("voice.best")).fontWeight(.semibold)
                Text(voice.map(detail) ?? voices.options.first?.name ?? "")
                    .font(.subheadline)
                    .foregroundStyle(Look.faintInk)
            }
        }
    }

    private func detail(_ voice: VoiceOption) -> String {
        let place = Locale.current.localizedString(forIdentifier: voice.language) ?? voice.language
        return "\(place), \(Copy.text("voice.quality.\(voice.quality)"))"
    }

    private func play() {
        stop()
        preview = Task {
            // Without this a phone on silent would play nothing, which looks like a broken voice.
            let session = AVAudioSession.sharedInstance()
            try? session.setCategory(.playback, mode: .spokenAudio, options: .duckOthers)
            try? session.setActive(true)
            await reader.speak(Copy.text("voice.sample"))
            if !Task.isCancelled { release() }
        }
    }

    private func stop() {
        guard let preview else { return }
        preview.cancel()
        self.preview = nil
        reader.stop()
        release()
    }

    private func release() {
        try? AVAudioSession.sharedInstance().setActive(false, options: .notifyOthersOnDeactivation)
    }
}
