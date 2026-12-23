import SwiftUI

/// Changes a protocol. Nothing reaches the library until Save, and then it is all one new
/// version.
struct ProtocolEditor: View {
    let id: UUID
    @State var content: ProtocolContent
    private let original: ProtocolContent

    @Environment(ItemKeeper<SavedProtocol>.self) private var library
    @Environment(\.dismiss) private var dismiss
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @State private var editing: StepForm?
    @State private var removed: RemovedStep<ProtocolStep>?
    @State private var problem: String?
    @State private var isAskingToDiscard = false
    @FocusState private var isTyping: Bool

    init(id: UUID, content: ProtocolContent) {
        self.id = id
        original = content
        _content = State(initialValue: content)
    }

    var body: some View {
        NavigationStack {
            // A list, because it brings drag to reorder and swipe to delete.
            List {
                Group {
                    if let problem { ProblemLabel(text: problem) }
                    words
                    Text(Copy.text("protocol.steps")).font(Look.title(.title3)).accessibilityAddTraits(.isHeader)
                    ForEach(Array(content.steps.enumerated()), id: \.element.id) { index, step in
                        row(step, index)
                    }
                    .onMove { content.steps.move(fromOffsets: $0, toOffset: $1) }
                    .onDelete { offsets in offsets.map { content.steps[$0].id }.forEach(remove) }
                    Button { editing = StepForm() } label: {
                        Label(Copy.text("protocol.step.add"), systemImage: "plus").frame(maxWidth: .infinity)
                    }
                    .buttonStyle(InkButtonStyle())
                }
                .listRowBackground(Color.clear)
                .listRowSeparator(.hidden)
                .listRowInsets(EdgeInsets(top: 6, leading: 20, bottom: 6, trailing: 20))
            }
            .listStyle(.plain)
            .scrollContentBackground(.hidden)
            .scrollDismissesKeyboard(.interactively)
            .animation(reduceMotion ? nil : .default, value: content.steps)
            .safeAreaInset(edge: .bottom) {
                StepUndoBar(removed: $removed, steps: $content.steps).padding(.horizontal, 16).padding(.bottom, 8)
            }
            .background { PageBackground() }
            .foregroundStyle(Look.ink)
            .navigationTitle(Copy.text("protocol.editor.title"))
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button(Copy.text("protocol.cancel")) {
                        if content == original { dismiss() } else { isAskingToDiscard = true }
                    }
                }
                ToolbarItem(placement: .confirmationAction) { Button(Copy.text("protocol.save"), action: save) }
                ToolbarItemGroup(placement: .keyboard) {
                    Spacer()
                    Button(Copy.text("protocol.done")) { isTyping = false }.fontWeight(.bold)
                }
            }
        }
        .tint(Look.accent)
        .interactiveDismissDisabled(content != original)
        .modifier(DiscardQuestion(isAsking: $isAskingToDiscard) { dismiss() })
        .sheet(item: $editing) { form in
            StepEditor(form: form, isNew: !content.steps.contains { $0.id == form.id }, done: put)
        }
        .onChange(of: content) { problem = nil }
        .sensoryFeedback(.warning, trigger: problem) { _, new in new != nil }
    }

    private var words: some View {
        VStack(alignment: .leading, spacing: 10) {
            entry("protocol.name", $content.name).font(Look.title(.title3))
            entry("protocol.notes", $content.notes)
        }
        .focused($isTyping)
    }

    private func entry(_ name: String, _ text: Binding<String>) -> some View {
        VStack(alignment: .leading, spacing: 6) {
            Text(Copy.text(name)).font(.headline).accessibilityHidden(true)
            TextField("", text: text, axis: .vertical)
                .lineLimit(1...8)
                .padding(.vertical, 12)
                .inkField()
                .accessibilityLabel(Copy.text(name))
        }
    }

    private func row(_ step: ProtocolStep, _ index: Int) -> some View {
        HStack(spacing: 4) {
            Button { editing = StepForm(step) } label: {
                StepCard(step: step, number: index + 1)
                    .frame(minHeight: 44)
                    .contentShape(Rectangle())
            }
            .buttonStyle(.plain)
            // Dragging is hard in gloves and with VoiceOver, so the menu can move a step too.
            Menu {
                Button(Copy.text("protocol.step.up"), systemImage: "arrow.up") { content.steps.swapAt(index, index - 1) }
                    .disabled(index == 0)
                Button(Copy.text("protocol.step.down"), systemImage: "arrow.down") { content.steps.swapAt(index, index + 1) }
                    .disabled(index == content.steps.count - 1)
                Button(Copy.text("protocol.delete"), systemImage: "trash", role: .destructive) {
                    remove(step.id)
                }
            } label: {
                Image(systemName: "ellipsis").font(.headline).foregroundStyle(Look.accent)
                    .frame(width: 44, height: 44)
                    .contentShape(Rectangle())
            }
            .accessibilityLabel(Copy.text("protocol.step.options", String(index + 1)))
        }
        .sketchCard()
    }

    private func remove(_ id: UUID) { removed = .take(id, from: &content.steps) }

    private func put(_ step: ProtocolStep) {
        if let index = content.steps.firstIndex(where: { $0.id == step.id }) {
            content.steps[index] = step
        } else {
            content.steps.append(step)
        }
    }

    private func save() {
        var edited = content
        edited.name = edited.name.trimmed
        do {
            try library.edit(id) { $0 = edited }
            dismiss()
        } catch {
            let isNameless = error as? ProtocolContent.Problem == .noName
            let words = Copy.text(isNameless ? "protocol.problem.noName" : "protocol.problem.other")
            problem = words
            AccessibilityNotification.Announcement(words).post()
        }
    }
}
