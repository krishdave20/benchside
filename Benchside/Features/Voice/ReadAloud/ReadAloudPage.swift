import SwiftUI

/// Forty lines to read aloud, one at a time, with how many of them came out right.
struct ReadAloudPage: View {
    @State private var reader: LineReader
    @State private var asksToForget = false
    @Environment(VoiceFlow.self) private var flow: VoiceFlow?
    @Environment(\.scenePhase) private var scenePhase
    @Environment(\.openURL) private var openURL

    init(flow: VoiceFlow) {
        _reader = State(initialValue: LineReader(
            // The same microphone as for a real request. It is free, because this page holds the flow.
            book: ReadingBook(), parser: flow.conversation.parser, listener: flow.listener, phrases: flow.phrases,
            names: flow.things?.names ?? []))
    }

    var body: some View {
        SettingsScroll(title: "reading.title") {
            VStack(alignment: .leading, spacing: 10) {
                Text(Copy.text("reading.body"))
                Text(Copy.text("reading.private")).font(.subheadline).foregroundStyle(Look.faintInk)
            }
            Picker(Copy.text("reading.place"), selection: $reader.place) {
                ForEach(LineReading.Place.allCases) { Text(Copy.text("reading.place.\($0.rawValue)")).tag($0) }
            }
            .pickerStyle(.segmented)
            card
            if !reader.book.readings.isEmpty {
                SettingsSection(title: "reading.score") { score }
                Button(Copy.text("reading.forget"), role: .destructive) { asksToForget = true }
                    .buttonStyle(InkButtonStyle())
                    .confirmationDialog(Copy.text("reading.forget.ask"), isPresented: $asksToForget, titleVisibility: .visible) {
                        Button(Copy.text("reading.forget"), role: .destructive) { reader.forgetAll() }
                    }
            }
        }
        // The microphone is for these lines while the page is open, so nothing read here is carried out.
        .onAppear { flow?.setHeld(true, by: .readAloud) }
        .onDisappear {
            reader.stop()
            flow?.setHeld(false, by: .readAloud)
        }
        .onChange(of: scenePhase) { _, phase in if phase == .background { reader.stop() } }
        .animation(.snappy, value: reader.state)
    }

    // MARK: The line

    @ViewBuilder private var card: some View {
        VStack(alignment: .leading, spacing: 18) {
            if let line = reader.line, let number = reader.number {
                Text(Copy.text("reading.number", String(number), String(ReadingLines.all.count)))
                    .font(.subheadline).monospacedDigit().foregroundStyle(Look.faintInk)
                Text(line).font(Look.title(.title)).fixedSize(horizontal: false, vertical: true)
                outcome
                buttons
            } else {
                Text(Copy.text("reading.done.\(reader.place.rawValue)")).font(Look.title(.title2))
                if reader.hasSkipped {
                    Button(Copy.text("reading.skipped")) { reader.bringBackSkipped() }.buttonStyle(InkButtonStyle())
                }
            }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .sketchCard()
    }

    @ViewBuilder private var outcome: some View {
        switch reader.state {
        case .ready: EmptyView()
        case .opening: Text(Copy.text("listen.wait")).foregroundStyle(Look.faintInk)
        case .listening(let words):
            Label(words.isEmpty ? Copy.text("listen.listening") : words, systemImage: "mic.fill").foregroundStyle(Look.accent)
        case .heard(let result, let words):
            VStack(alignment: .leading, spacing: 6) {
                Label(Copy.text("reading.result.\(result.rawValue)"), systemImage: result.isRight ? "checkmark.circle" : "xmark.circle")
                    .font(.headline)
                Text(Copy.text("reading.heard", words)).foregroundStyle(Look.faintInk)
            }
            .accessibilityElement(children: .combine)
        case .problem(let problem):
            Label(Copy.text("problem.\(problem.rawValue)"), systemImage: "mic.slash.fill").font(.headline)
            if problem.isFixedInSettings {
                Button(Copy.text("problem.settings")) { URL(string: UIApplication.openSettingsURLString).map { openURL($0) } }
                    .buttonStyle(InkButtonStyle())
            }
        }
    }

    /// Wide ones, because they get tapped with gloves on.
    @ViewBuilder private var buttons: some View {
        VStack(spacing: 12) {
            switch reader.state {
            case .ready, .problem:
                wide("reading.read", isProminent: true) { reader.read() }
                wide("reading.skip") { reader.skip() }
            case .opening: wide("reading.stop") { reader.stop() }
            case .listening:
                wide("reading.finish", isProminent: true) { reader.finish() }
                wide("reading.stop") { reader.stop() }
            case .heard:
                wide("reading.next", isProminent: true) { reader.next() }
                wide("reading.again") { reader.read() }
            }
        }
        .font(.headline)
    }

    private func wide(_ title: String, isProminent: Bool = false, action: @escaping () -> Void) -> some View {
        Button(action: action) { Text(Copy.text(title)).frame(maxWidth: .infinity) }
            .buttonStyle(InkButtonStyle(isProminent: isProminent))
    }

    // MARK: The score

    private var score: some View {
        VStack(alignment: .leading, spacing: 20) {
            ForEach(LineReading.Place.allCases) { place in
                let score = reader.score(in: place)
                if score.total > 0 {
                    VStack(alignment: .leading, spacing: 8) {
                        Text(Copy.text("reading.place.\(place.rawValue)")).font(Look.title(.headline)).accessibilityAddTraits(.isHeader)
                        ForEach(LineResult.allCases, id: \.self) { result in
                            HStack(alignment: .firstTextBaseline) {
                                Text(Copy.text("reading.score.\(result.rawValue)")).frame(maxWidth: .infinity, alignment: .leading)
                                Text(Copy.text("reading.score.count", String(score[result]), String(score.total))).monospacedDigit()
                            }
                            .accessibilityElement(children: .combine)
                        }
                    }
                }
            }
        }
        .sketchCard()
    }
}
