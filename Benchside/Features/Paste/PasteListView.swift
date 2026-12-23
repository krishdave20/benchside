import SwiftUI

/// The quiet way in, for the add screen of a list. It opens the paste screen, and `done` gets the
/// undo once something was added.
struct PasteLink: View {
    let job: PasteJob
    var done: (UndoOffer?) -> Void = { _ in }
    @State private var isOpen = false

    var body: some View {
        Button { isOpen = true } label: {
            Text(Copy.text("paste.link")).underline().frame(maxWidth: .infinity, minHeight: 44).contentShape(Rectangle())
        }
        // In a list, any other style makes the whole row a button.
        .buttonStyle(.borderless)
        .foregroundStyle(Look.accent)
        .sheet(isPresented: $isOpen) { PasteListView(job: job, done: done) }
    }
}

/// Paste or type a list, then check it on the next screen. Nothing is saved before that.
struct PasteListView: View {
    let job: PasteJob
    var done: (UndoOffer?) -> Void = { _ in }
    @Environment(\.dismiss) private var dismiss
    @State private var source = ""
    @State private var checking: PasteSheet?
    @State private var problem: String?
    @State private var isAskingToDiscard = false
    @FocusState private var isTyping: Bool

    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(alignment: .leading, spacing: 16) {
                    Text(Copy.text("paste.hint")).foregroundStyle(Look.faintInk)
                    PasteButton(payloadType: String.self) { texts in
                        // The closure is not tied to the main thread, and screen state is.
                        Task { @MainActor in add(texts.joined(separator: "\n")) }
                    }
                    .buttonBorderShape(.capsule)
                    .controlSize(.large)
                    editor
                    Text(Copy.text("paste.columns.\(job.kind.rawValue)")).font(.footnote).foregroundStyle(Look.faintInk)
                    if let problem { ProblemLabel(text: problem).sketchCard() }
                    Button(action: check) { Text(Copy.text("paste.check")).frame(maxWidth: .infinity) }
                        .buttonStyle(InkButtonStyle(isProminent: true))
                        .disabled(source.isBlank)
                        .opacity(source.isBlank ? 0.5 : 1)
                }
                .padding(20)
            }
            .scrollDismissesKeyboard(.interactively)
            .background { PageBackground() }
            .foregroundStyle(Look.ink)
            .navigationTitle(Copy.text("paste.title"))
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button(Copy.text("protocol.cancel")) { if source.isBlank { dismiss() } else { isAskingToDiscard = true } }
                }
                ToolbarItemGroup(placement: .keyboard) {
                    Spacer()
                    Button(Copy.text("protocol.done")) { isTyping = false }.fontWeight(.bold)
                }
            }
            .navigationDestination(item: $checking) { sheet in
                PasteCheckView(job: job, sheet: sheet) { offer in
                    dismiss()
                    done(offer)
                }
            }
        }
        .tint(Look.accent)
        .interactiveDismissDisabled(!source.isBlank)
        .modifier(DiscardQuestion(isAsking: $isAskingToDiscard) { dismiss() })
        .onChange(of: source) { problem = nil }
    }

    private var editor: some View {
        TextEditor(text: $source)
            .focused($isTyping)
            .scrollContentBackground(.hidden)
            // Autocorrect would change reagent names.
            .autocorrectionDisabled()
            .frame(minHeight: 180, maxHeight: 300)
            .padding(10)
            .background(alignment: .topLeading) {
                if source.isEmpty {
                    Text(Copy.text("paste.placeholder")).foregroundStyle(Look.faintInk).padding(18).accessibilityHidden(true)
                }
            }
            .background(Look.card, in: SketchBox(corner: 14))
            .overlay { SketchBox(corner: 14).stroke(Look.ink, lineWidth: isTyping ? Look.line : 1.5) }
            .accessibilityLabel(Copy.text("paste.text"))
    }

    /// Goes after what is there, so nothing typed is lost. On its own it is checked at once.
    private func add(_ text: String) {
        let isAlone = source.isBlank
        source = isAlone ? text : source + "\n" + text
        if isAlone { check() }
    }

    private func check() {
        isTyping = false
        let sheet = PasteSheet(source, kind: job.kind)
        guard sheet.isEmpty else { checking = sheet; return }
        // After the change to `source` has been seen, which clears the last problem.
        Task { @MainActor in
            problem = Copy.text("paste.empty")
            AccessibilityNotification.Announcement(Copy.text("paste.empty")).post()
        }
    }
}
