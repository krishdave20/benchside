import SwiftUI

/// One big page to write on. The draft is saved as it is typed, so closing the sheet or the app
/// halfway through a sentence keeps it.
struct NoteSheet: View {
    /// The tags someone picks. `voice` is set by the app.
    private static let choices: [Note.Tag] = [.question, .toDo, .dayEnd]

    /// Nil writes a new note.
    var editing: LogEntry?
    /// A session to add the note to, running or ended. Nil puts it in the running one.
    var into: Session.ID?
    @AppStorage("note.draft") private var draft = ""
    @State private var edited = ""
    @State private var tags: Set<Note.Tag> = []
    @State private var home = NoteHome.asSession
    @State private var isFiling = false
    @FocusState private var isFocused: Bool
    @Environment(SessionLog.self) private var log
    @Environment(TopicBook.self) private var topics
    @Environment(\.dismiss) private var dismiss

    /// The draft is for the running session or no session. Anything else must not end up in it.
    private var usesDraft: Bool { editing == nil && into == nil }
    private var words: Binding<String> { usesDraft ? $draft : $edited }

    private var isChanged: Bool { into != nil ? !edited.isBlank : editing?.note.map { $0.text != edited || $0.tags != tags || editing?.home != home } ?? false }

    /// A new note goes in the running session.
    private var session: Session? { if let editing { log.session(with: editing.id) } else { into.flatMap { log[$0] } ?? log.current } }

    private var topic: String? {
        switch home {
        case .asSession: topics.list.label(session?.topic)
        case .chosen(let id): topics.list.label(id) ?? Copy.text("topic.loose")
        }
    }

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
                .navigationTitle(Copy.text(editing != nil ? "note.edit" : into == nil ? "note.title" : "session.addNote"))
                .navigationBarTitleDisplayMode(.inline)
                .toolbar {
                    ToolbarItem(placement: .cancellationAction) {
                        Button(Copy.text("note.close")) { dismiss() }
                    }
                }
                .safeAreaInset(edge: .bottom) {
                    VStack(spacing: 12) {
                        topicButton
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
            if let note = editing?.note { (edited, tags, home) = (note.text, note.tags, editing?.home ?? .asSession) }
            isFocused = true
        }
    }

    private func save() {
        if let editing {
            log.editNote(editing.id, text: edited, tags: tags)
            if editing.home != home { topics.file(note: editing.id, home) }
        } else if log.writeNote(words.wrappedValue, tags: tags, in: into, home: home) != nil, usesDraft {
            draft = ""
        }
    }

    private var topicButton: some View {
        Button { isFiling = true } label: {
            Label(topic ?? Copy.text("topic.pick"), systemImage: topic == nil ? "bookmark" : "bookmark.fill")
                .font(.headline)
                .lineLimit(1)
                .frame(maxWidth: .infinity, minHeight: 44, alignment: .leading)
                .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .foregroundStyle(Look.accent)
        .accessibilityHint(topic == nil ? "" : Copy.text("topic.change.hint"))
        .sheet(isPresented: $isFiling) { TopicPicker(home: home, session: session) { home = $0 } }
    }

    private var tagButtons: some View {
        // As many to a line as fit, so there is room left to write.
        Wrap(spacing: 8, lineSpacing: 8, isCentered: false) { ForEach(Self.choices, id: \.self, content: tagButton) }
            .frame(maxWidth: .infinity, alignment: .leading)
    }

    private func tagButton(_ tag: Note.Tag) -> some View {
        let isOn = tags.contains(tag)
        return Button {
            tags.formSymmetricDifference([tag])
        } label: {
            Label(Copy.text("note.tag.\(tag.rawValue)"), systemImage: isOn ? "checkmark.circle.fill" : "circle")
                .lineLimit(1)
        }
        .buttonStyle(InkButtonStyle())
        .accessibilityAddTraits(isOn ? .isSelected : [])
    }
}
