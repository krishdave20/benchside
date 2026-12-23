import SwiftUI

/// The note at the bench: one big page with the keyboard up, and nothing to choose. Closing it in
/// any way puts the words in the session. Tags and topics are one tap away, on the usual page.
struct GlovePad: View {
    /// The same draft as `NoteSheet`, so words left behind in one turn up in the other.
    @AppStorage("note.draft") private var draft = ""
    @State private var showsEverything = false
    @FocusState private var isFocused: Bool
    @Environment(SessionLog.self) private var log
    @Environment(\.dismiss) private var dismiss

    var body: some View {
        if showsEverything { NoteSheet() } else { pad }
    }

    private var pad: some View {
        NavigationStack {
            TextEditor(text: $draft)
                .font(.system(.largeTitle, design: .rounded, weight: .semibold))
                .scrollContentBackground(.hidden)
                .focused($isFocused)
                .padding(12)
                .background(Look.card, in: SketchBox())
                .overlay { SketchBox().stroke(Look.ink, lineWidth: Look.line) }
                .accessibilityLabel(Copy.text("note.label"))
                .padding(16)
                .background { PageBackground() }
                .foregroundStyle(Look.ink)
                .navigationTitle(Copy.text("glove.title"))
                .navigationBarTitleDisplayMode(.inline)
                .toolbar {
                    ToolbarItem(placement: .primaryAction) {
                        Button(Copy.text("glove.more")) { showsEverything = true }
                    }
                }
                .safeAreaInset(edge: .bottom) {
                    VStack(spacing: 8) {
                        if log.isInSession { Text(Copy.text("glove.saves")).font(.footnote).foregroundStyle(Look.faintInk) }
                        Button { dismiss() } label: { Text(Copy.text("glove.done")).frame(maxWidth: .infinity) }
                            .buttonStyle(InkButtonStyle(isProminent: true))
                            .environment(\.atBench, true)
                    }
                    .padding([.horizontal, .bottom], 16)
                }
        }
        .tint(Look.accent)
        .onAppear { isFocused = true }
        .onDisappear { if !showsEverything { log.takeDraft(&draft) } }
    }
}

extension SessionLog {
    /// Writes a draft down as a note and empties it. A blank one is left alone.
    @discardableResult func takeDraft(_ draft: inout String) -> Bool {
        guard writeNote(draft) != nil else { return false }
        draft = ""
        return true
    }
}
