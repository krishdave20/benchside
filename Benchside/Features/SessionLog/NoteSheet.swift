import SwiftUI

/// One big page to write on. The draft is saved as it is typed, so closing the sheet or the app
/// halfway through a sentence keeps it.
struct NoteSheet: View {
    /// The tags someone picks. `voice` is set by the app.
    private static let choices: [Note.Tag] = [.question, .dayEnd]

    /// Nil writes a new note.
    var editing: LogEntry?
    @AppStorage("note.draft") private var draft = ""
    @State private var edited = ""
    @State private var tags: Set<Note.Tag> = []
    @FocusState private var isFocused: Bool
    @Environment(SessionLog.self) private var log
    @Environment(\.dismiss) private var dismiss

    /// A change to an old note stays out of the draft, which may hold another one.
    private var words: Binding<String> { editing == nil ? $draft : $edited }

    private var isChanged: Bool { editing?.note.map { $0.text != edited || $0.tags != tags } ?? false }

    var body: some View {
        let text = words.wrappedValue
        NavigationStack {
            TextEditor(text: words)
                .font(.title2)
                .scrollContentBackground(.hidden)
                .focused($isFocused)
                .padding(12)
                .background(Look.card, in: SketchBox())
                .overlay { SketchBox().stroke(Look.ink, lineWidth: Look.line) }
                .accessibilityLabel(Copy.text("note.label"))
                .padding(16)
                .background { PageBackground() }
                .foregroundStyle(Look.ink)
                .navigationTitle(Copy.text(editing == nil ? "note.title" : "note.edit"))
                .navigationBarTitleDisplayMode(.inline)
                .toolbar {
                    ToolbarItem(placement: .cancellationAction) {
                        Button(Copy.text("note.close")) { dismiss() }
                    }
                }
                .safeAreaInset(edge: .bottom) {
                    VStack(spacing: 12) {
                        tagButtons
                        Button {
                            save()
                            dismiss()
                        } label: {
                            Text(Copy.text("note.save")).frame(maxWidth: .infinity)
                        }
                        .buttonStyle(InkButtonStyle(isProminent: true))
                        .environment(\.atBench, true)
                        .disabled(text.isBlank)
                        .opacity(text.isBlank ? 0.5 : 1)
                    }
                    .padding([.horizontal, .bottom], 16)
                }
        }
        .tint(Look.accent)
        // A swipe must not throw away a change. Close still does.
        .interactiveDismissDisabled(isChanged)
        .onAppear {
            if let note = editing?.note { (edited, tags) = (note.text, note.tags) }
            isFocused = true
        }
    }

    private func save() {
        if let editing {
            log.editNote(editing.id, text: edited, tags: tags)
        } else if log.addNote(draft, tags: tags) {
            draft = ""
        }
    }

    private var tagButtons: some View {
        ViewThatFits(in: .horizontal) {
            HStack(spacing: 12) { ForEach(Self.choices, id: \.self, content: tagButton) }
            VStack(spacing: 8) { ForEach(Self.choices, id: \.self, content: tagButton) }
        }
    }

    private func tagButton(_ tag: Note.Tag) -> some View {
        let isOn = tags.contains(tag)
        return Button {
            tags.formSymmetricDifference([tag])
        } label: {
            Label(Copy.text("note.tag.\(tag.rawValue)"), systemImage: isOn ? "checkmark.circle.fill" : "circle")
                .lineLimit(1)
                .frame(maxWidth: .infinity)
        }
        .buttonStyle(InkButtonStyle())
        .accessibilityAddTraits(isOn ? .isSelected : [])
    }
}
