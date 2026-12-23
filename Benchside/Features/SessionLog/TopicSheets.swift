import SwiftUI

struct SessionTopicPicker: View {
    let id: Session.ID
    @Environment(SessionLog.self) private var log
    @Environment(TopicBook.self) private var topics

    var body: some View {
        TopicPicker(home: .chosen(log[id]?.topic)) { home in
            if case .chosen(let topic) = home { topics.file(id, in: topic) }
        }
    }
}

struct NoteTopicPicker: View {
    let id: LogEntry.ID
    @Environment(SessionLog.self) private var log
    @Environment(TopicBook.self) private var topics

    var body: some View {
        TopicPicker(home: log.entry(id)?.home ?? .asSession, session: log.session(with: id)) { topics.file(note: id, $0) }
    }
}

/// Where one session or note goes. Loose pages is a choice like the others.
struct TopicPicker: View {
    let home: NoteHome
    /// The session a note is in. The note can go back to being filed with it.
    var session: Session?
    let choose: (NoteHome) -> Void
    @State private var adding: TopicDraft?
    @Environment(TopicBook.self) private var topics
    @Environment(\.dismiss) private var dismiss

    var body: some View {
        let outline = topics.list.outline
        TopicSheet(title: "topic.file") {
            if let session {
                let label = topics.list.label(session.topic) ?? Copy.text("topic.loose")
                choice(Copy.text("topic.asSession", label), isChosen: home == .asSession, home: .asSession)
            }
            ForEach(Array(outline.enumerated()), id: \.element.id) { index, topic in
                TopicChoice(topic: topic, isChosen: topic.id == chosen) { file(.chosen(topic.id)) }
                    .onSheet(row: index, of: outline.count)
            }
            choice(Copy.text("topic.loose"), isChosen: isLoose, home: .chosen(nil))
            Button { adding = TopicDraft() } label: {
                Label(Copy.text("topic.new"), systemImage: "plus").frame(maxWidth: .infinity)
            }
            .buttonStyle(InkButtonStyle())
            .onPage()
        }
        .sheet(item: $adding) { draft in TopicEditor(draft: draft) { file(.chosen($0.id)) } }
    }

    private var chosen: Topic.ID? { if case .chosen(let id) = home { topics.list[id]?.id } else { nil } }
    /// A note that follows its session has the first row ticked instead.
    private var isLoose: Bool { chosen == nil && !(session != nil && home == .asSession) }

    private func choice(_ words: String, isChosen: Bool, home: NoteHome) -> some View {
        Button { file(home) } label: { ChoiceLabel(words: words, isChosen: isChosen) }
            .accessibilityAddTraits(isChosen ? .isSelected : [])
            .onSheet()
    }

    private func file(_ home: NoteHome) {
        choose(home)
        dismiss()
    }
}

/// Which topic takes over everything from this one.
struct MergePicker: View {
    let id: Topic.ID
    let merged: () -> Void
    @Environment(TopicBook.self) private var topics
    @Environment(\.dismiss) private var dismiss

    var body: some View {
        let choices = topics.list.canMerge(id)
        TopicSheet(title: "topic.merge") {
            Text(Copy.text("topic.merge.body")).foregroundStyle(Look.faintInk).onPage()
            ForEach(Array(choices.enumerated()), id: \.element.id) { index, topic in
                TopicChoice(topic: topic, isChosen: false) {
                    topics.merge(id, into: topic.id)
                    dismiss()
                    merged()
                }
                .onSheet(row: index, of: choices.count)
            }
        }
    }
}

private struct TopicSheet<Rows: View>: View {
    let title: String
    @ViewBuilder let rows: Rows
    @Environment(\.dismiss) private var dismiss

    var body: some View {
        NavigationStack {
            List { rows }
                .buttonStyle(.plain)
                .inkList()
                .navigationTitle(Copy.text(title))
                .navigationBarTitleDisplayMode(.inline)
                .toolbar {
                    ToolbarItem(placement: .cancellationAction) { Button(Copy.text("entry.cancel")) { dismiss() } }
                }
        }
        .tint(Look.accent)
        .presentationDetents([.medium, .large])
    }
}

private struct TopicChoice: View {
    let topic: Topic
    let isChosen: Bool
    let choose: () -> Void
    @Environment(TopicBook.self) private var topics

    var body: some View {
        Button(action: choose) {
            ChoiceLabel(words: topic.name, isChosen: isChosen)
                .padding(.leading, topics.list.parent(of: topic.id) == nil ? 0 : 28)
        }
        .accessibilityLabel(topics.list.label(topic.id) ?? topic.name)
        .accessibilityAddTraits(isChosen ? .isSelected : [])
    }
}

private struct ChoiceLabel: View {
    let words: String
    let isChosen: Bool

    var body: some View {
        HStack {
            Text(words).font(.system(.title3, design: .rounded, weight: .semibold))
            Spacer(minLength: 0)
            if isChosen { Image(systemName: "checkmark").foregroundStyle(Look.accent).accessibilityHidden(true) }
        }
        .frame(minHeight: 44)
        .contentShape(Rectangle())
    }
}

/// The form for one topic: a name, and the topic it is in if any.
struct TopicEditor: View {
    @State var draft: TopicDraft
    var saved: (Topic) -> Void = { _ in }
    @State private var problem: TopicDraft.Problem?
    @FocusState private var isNaming: Bool
    @Environment(TopicBook.self) private var topics
    @Environment(\.dismiss) private var dismiss

    /// The topics that this one can go in.
    private var parents: [Topic] { topics.list.top.filter { topics.list.canPut(draft.id, inside: $0.id) } }

    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(alignment: .leading, spacing: 18) {
                    VStack(alignment: .leading, spacing: 16) {
                        Text(Copy.text("topic.name")).font(.headline).accessibilityHidden(true)
                        TextField("", text: $draft.name, prompt: Text(Copy.text("topic.name.hint")))
                            .submitLabel(.done)
                            .focused($isNaming)
                            .inkField(isFocused: isNaming)
                            .accessibilityLabel(Copy.text("topic.name"))
                        if !parents.isEmpty {
                            Picker(Copy.text("topic.inside"), selection: $draft.inside) {
                                Text(Copy.text("topic.inside.none")).tag(Topic.ID?.none)
                                ForEach(parents) { Text($0.name).tag(Optional($0.id)) }
                            }
                            .pickerStyle(.navigationLink)
                            .frame(minHeight: 44)
                        }
                    }
                    .sketchCard()
                    if let problem {
                        Label(Copy.text("topic.problem.\(problem)"), systemImage: "exclamationmark.triangle.fill")
                            .font(.headline)
                            .symbolRenderingMode(.multicolor)
                            .sketchCard()
                    }
                    Button(action: save) { Text(Copy.text("topic.save")).frame(maxWidth: .infinity) }
                        .buttonStyle(InkButtonStyle(isProminent: true))
                }
                .padding(20)
            }
            .scrollDismissesKeyboard(.interactively)
            .background { PageBackground() }
            .foregroundStyle(Look.ink)
            .navigationTitle(Copy.text(draft.isNew ? "topic.new" : "topic.edit"))
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) { Button(Copy.text("entry.cancel")) { dismiss() } }
            }
        }
        .tint(Look.accent)
        .onAppear { isNaming = draft.isNew }
        .onChange(of: draft) { problem = nil }
        .sensoryFeedback(.warning, trigger: problem) { _, new in new != nil }
    }

    private func save() {
        do {
            let topic = try draft.topic(in: topics.list)
            topics.put(topic)
            dismiss()
            saved(topic)
        } catch {
            problem = error as? TopicDraft.Problem
            if let problem { AccessibilityNotification.Announcement(Copy.text("topic.problem.\(problem)")).post() }
        }
    }
}
