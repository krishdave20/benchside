import AVFAudio
import SwiftUI

/// Picks the voice. Tapping a row chooses it and plays a line in it.
struct VoicePicker: View {
    let voices: VoiceCatalog
    @State private var reader: SpeechReader
    @State private var preview: Task<Void, Never>?

    init(voices: VoiceCatalog) {
        self.voices = voices
        _reader = State(initialValue: SpeechReader(voices: voices))
    }

    var body: some View {
        List {
            if voices.options.isEmpty {
                Text(Copy.text("voice.none")).listRowBackground(Look.card)
            } else {
                if voices.hasOnlyBasicVoices { basicOnly }
                Section {
                    row(title: Copy.text("voice.best"), detail: voices.options.first?.name ?? "", id: nil)
                    ForEach(voices.options) { voice in
                        row(title: voice.name, detail: detail(voice), id: voice.id)
                    }
                }
                .listRowBackground(Look.card)
            }
            if !voices.hasOnlyBasicVoices {
                Section(Copy.text("voice.more")) { Text(Copy.text("voice.steps")) }
                    .listRowBackground(Look.card)
            }
        }
        .foregroundStyle(Look.ink)
        .scrollContentBackground(.hidden)
        .background { PageBackground() }
        .navigationTitle(Copy.text("settings.voice"))
        .navigationBarTitleDisplayMode(.inline)
        .task { await voices.refresh() }
        .onDisappear { stop() }
    }

    private var basicOnly: some View {
        Section {
            HStack(alignment: .top, spacing: 14) {
                Labware(kind: .tube, mood: .unsure).frame(height: 76)
                VStack(alignment: .leading, spacing: 6) {
                    Text(Copy.text("voice.basicOnly.title")).font(Look.title(.headline))
                    Text(Copy.text("voice.basicOnly.body"))
                }
            }
            Text(Copy.text("voice.steps"))
        }
        .listRowBackground(Look.card)
    }

    private func row(title: String, detail: String, id: String?) -> some View {
        Button {
            voices.chosenID = id
            play()
        } label: {
            HStack {
                VStack(alignment: .leading, spacing: 2) {
                    Text(title).fontWeight(.semibold)
                    Text(detail).font(.subheadline).foregroundStyle(Look.faintInk)
                }
                Spacer()
                if voices.chosenID == id {
                    Image(systemName: "checkmark").fontWeight(.bold).foregroundStyle(Look.accent)
                }
            }
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .accessibilityAddTraits(voices.chosenID == id ? .isSelected : [])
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
