import SwiftUI

/// One plate, on the screen it was left on, with the ways on to its mix, its labels and the Notebook.
struct PlatePage: View {
    private enum Stop: Hashable { case mix(UUID), labels }

    let id: UUID
    @Environment(ItemKeeper<PlateSheet>.self) private var keeper
    @Environment(SessionLog.self) private var log
    @Environment(\.dismiss) private var dismiss
    @State private var offer: UndoOffer?
    @State private var stop: Stop?
    @State private var writing: WordsRequest?
    private let text = PlateText()

    init(id: UUID) { self.id = id }

    var body: some View {
        Group {
            if let sheet = keeper[id] {
                let saved = Binding(get: { keeper[id] ?? sheet }, set: { if $0 != keeper[id] { keeper.put($0) } })
                VStack(spacing: 0) {
                    if keeper.notice != nil { PlateNotice().padding(16) }
                    switch sheet.stage {
                    case .setup: PlateSetup(sheet: saved, offer: $offer) { stop = .mix($0) }
                    case .painting: PlatePainting(sheet: saved)
                    case .filling: PlateFilling(sheet: saved) { write(about: sheet.map) }.filledByVoice(.plate(id))
                    }
                }
                .navigationTitle(text.title(sheet.map))
                .toolbar {
                    ToolbarItemGroup(placement: .topBarTrailing) {
                        if sheet.stage == .filling { TalkButton() }
                        if sheet.map.layout != nil || !sheet.map.samples.isEmpty { more(saved) }
                    }
                }
                .recordsAnswer(sheet.map.record.map { LoggedCalculation($0) }, isTyping: sheet.stage != .filling, kept: saved.kept)
            }
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .background { PageBackground() }
        .foregroundStyle(Look.ink)
        .navigationBarTitleDisplayMode(.inline)
        .navigationDestination(item: $stop) { stop in
            switch stop {
            case .mix(let mix): MixPage(id: mix, cameFrom: id)
            case .labels: PlateLabelsView(id: id)
            }
        }
        .asksForWords($writing)
        .offersUndo($offer)
        .onChange(of: keeper[id] == nil) { _, isGone in if isGone { dismiss() } }
    }

    private func more(_ sheet: Binding<PlateSheet>) -> some View {
        let map = sheet.wrappedValue.map
        return Menu {
            if let layout = map.layout.map({ LoggedCalculation($0) }) {
                // Nothing to see on a plate that is still a plan.
                if sheet.wrappedValue.stage == .filling || !map.marks.isEmpty {
                    Button(Copy.text("plate.saw"), systemImage: "square.and.pencil") { write(about: map) }
                }
                if sheet.wrappedValue.kept.holds(layout) {
                    Button(Copy.text("plate.layout.kept"), systemImage: "checkmark") {}.disabled(true)
                } else {
                    Button(Copy.text("plate.layout.keep"), systemImage: "square.and.arrow.down") { keep(layout, sheet) }
                }
            }
            if !map.samples.isEmpty {
                Button(Copy.text("plate.labels"), systemImage: "tag") { stop = .labels }
            }
            if !map.marks.isEmpty {
                Button(Copy.text("plate.again"), systemImage: "arrow.counterclockwise") {
                    let before = sheet.wrappedValue
                    sheet.wrappedValue.startAgain()
                    offer = UndoOffer(words: Copy.text("plate.again.done")) { [keeper] in keeper.put(before) }
                }
            }
        } label: {
            Image(systemName: "ellipsis.circle").frame(minWidth: 44, minHeight: 44)
        }
        .accessibilityLabel(Copy.text("plate.more", text.title(map)))
    }

    // MARK: The Notebook

    /// The plate as it is now, also half filled or only planned. The record says which.
    private func keep(_ layout: LoggedCalculation, _ sheet: Binding<PlateSheet>) {
        let before = sheet.wrappedValue.kept
        guard sheet.wrappedValue.kept.keep(layout, in: log) else { return }
        let entry = log.isInSession ? log.current?.entries.last?.id : log.notes.first?.id
        confirm(entry) { sheet.wrappedValue.kept = before }
    }

    private func write(about map: PlateMap) {
        writing = WordsRequest(title: Copy.text("plate.saw.title"), about: text.title(map)) { words in
            guard let note = log.writeNote(text.note(words, about: map)) else { return }
            confirm(note)
        }
    }

    private func confirm(_ entry: LogEntry.ID?, undoing: @escaping @MainActor () -> Void = {}) {
        offer = UndoOffer(words: Copy.text(log.isNotSaved ? "log.notSaved" : "calc.kept")) { [log] in
            guard let entry, log.remove(entry) else { return }
            // It was only just written, so the Notebook need not offer to bring it back.
            if let removed = log.removed { log.forgetRemoved(removed.id) }
            undoing()
        }
    }
}
