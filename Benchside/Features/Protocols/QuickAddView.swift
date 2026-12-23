import SwiftUI
import UniformTypeIdentifiers

/// The one place to add a protocol: paste, type or open the steps, then check them on the next
/// screen. Any later way in only has to make a `ProtocolDraft` for that same screen.
struct QuickAddView: View {
    /// Gets the ID of the protocol once it is saved.
    let saved: (UUID) -> Void
    @Environment(\.dismiss) private var dismiss
    @State private var source = ""
    @State private var fileName: String?
    @State private var draft: ProtocolDraft?
    @State private var problem: String?
    @State private var isPickingFile = false
    @State private var isAskingToDiscard = false
    @State private var isNaming = false
    @State private var newName = ""
    @Environment(ItemKeeper<SavedProtocol>.self) private var library
    @Environment(StarterShelf.self) private var shelf
    @Environment(ProfileKeeper.self) private var keeper
    @FocusState private var isTyping: Bool

    /// Markdown has no constant of its own, so it is looked up by its file ending.
    private static let fileTypes = [UTType.plainText, UTType(filenameExtension: "md")].compactMap(\.self)

    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(alignment: .leading, spacing: 16) {
                    Text(Copy.text("protocol.paste.hint")).foregroundStyle(Look.faintInk)
                    editor
                    // Side by side if they fit, and stacked if the text is large.
                    ViewThatFits(in: .horizontal) {
                        HStack(spacing: 12) { sources }
                        VStack(alignment: .leading, spacing: 12) { sources }
                    }
                    if let problem { ProblemLabel(text: problem).sketchCard() }
                    Button(action: check) { Text(Copy.text("protocol.paste.check")).frame(maxWidth: .infinity) }
                        .buttonStyle(InkButtonStyle(isProminent: true))
                    if source.isBlank {
                        Button { isNaming = true } label: {
                            Text(Copy.text("protocol.add.blank")).underline().frame(maxWidth: .infinity, minHeight: 44)
                        }
                        if shelf.hasHidden(for: keeper.profile.fields) {
                            Button {
                                shelf.showAll(for: keeper.profile.fields)
                                dismiss()
                            } label: {
                                Text(Copy.text("protocol.starters.showHidden")).underline().frame(maxWidth: .infinity, minHeight: 44)
                            }
                        }
                    }
                }
                .padding(20)
            }
            .scrollDismissesKeyboard(.interactively)
            .background { PageBackground() }
            .foregroundStyle(Look.ink)
            .navigationTitle(Copy.text("protocol.paste.title"))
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
            .navigationDestination(item: $draft) { draft in
                StepCheckView(draft: draft, name: draft.name ?? fileName ?? "") {
                    saved($0)
                    dismiss()
                }
            }
        }
        .tint(Look.accent)
        .interactiveDismissDisabled(!source.isBlank)
        .modifier(DiscardQuestion(isAsking: $isAskingToDiscard) { dismiss() })
        .alert(Copy.text("protocol.name.title"), isPresented: $isNaming) {
            TextField(Copy.text("protocol.name"), text: $newName)
            Button(Copy.text("protocol.cancel"), role: .cancel) {}
            Button(Copy.text("protocol.create"), action: createBlank)
        }
        .fileImporter(isPresented: $isPickingFile, allowedContentTypes: Self.fileTypes, onCompletion: open)
        .onChange(of: source) { problem = nil }
    }

    private var editor: some View {
        TextEditor(text: $source)
            .focused($isTyping)
            .scrollContentBackground(.hidden)
            // Autocorrect would change reagent names.
            .autocorrectionDisabled()
            .frame(minHeight: 220, maxHeight: 340)
            .padding(10)
            .background(alignment: .topLeading) {
                if source.isEmpty {
                    Text(Copy.text("protocol.paste.placeholder")).foregroundStyle(Look.faintInk).padding(18)
                        .accessibilityHidden(true)
                }
            }
            .background(Look.card, in: SketchBox(corner: 14))
            .overlay { SketchBox(corner: 14).stroke(Look.ink, lineWidth: isTyping ? Look.line : 1.5) }
            .accessibilityLabel(Copy.text("protocol.paste.text"))
    }

    @ViewBuilder private var sources: some View {
        // The system's button. It pastes without the "allow paste" question, since the tap
        // itself is the permission.
        PasteButton(payloadType: String.self) { texts in
            // The closure is not tied to the main thread, and screen state is.
            Task { @MainActor in add(texts.joined(separator: "\n")) }
        }
        .buttonBorderShape(.capsule)
        .controlSize(.large)
        Button { isPickingFile = true } label: { Label(Copy.text("protocol.paste.file"), systemImage: "folder") }
            .buttonStyle(InkButtonStyle())
    }

    /// Goes after what is there, so nothing typed is lost.
    private func add(_ text: String) {
        source = source.isBlank ? text : source + "\n" + text
    }

    private func open(_ result: Result<URL, any Error>) {
        do {
            let url = try result.get()
            let text = try ProtocolTextFile.read(url)
            if source.isBlank { fileName = url.deletingPathExtension().lastPathComponent }
            add(text)
        } catch let problem as ProtocolTextFile.Problem {
            switch problem {
            case .tooLarge: show("protocol.file.tooLarge")
            case .notText: show("protocol.file.notText")
            case .unreadable: show("protocol.file.unreadable")
            }
        } catch {
            show("protocol.file.unreadable")
        }
    }

    private func createBlank() {
        // Only a blank name can be refused, and then nothing is added.
        guard let id = try? library.add(ProtocolContent(name: newName.trimmed)) else { return }
        saved(id)
        dismiss()
    }

    private func check() {
        isTyping = false
        let read = ProtocolDraft(source)
        if read.steps.isEmpty { show("protocol.paste.empty") } else { draft = read }
    }

    private func show(_ key: String) {
        // After the change to `source` has been seen, which clears the last problem.
        Task { @MainActor in
            problem = Copy.text(key)
            AccessibilityNotification.Announcement(Copy.text(key)).post()
        }
    }
}

/// Asks before typed work is thrown away.
struct DiscardQuestion: ViewModifier {
    @Binding var isAsking: Bool
    let discard: () -> Void

    func body(content: Content) -> some View {
        content.confirmationDialog(
            Copy.text("protocol.discard.title"), isPresented: $isAsking, titleVisibility: .visible
        ) {
            Button(Copy.text("protocol.discard"), role: .destructive, action: discard)
            Button(Copy.text("protocol.discard.keep"), role: .cancel) {}
        }
    }
}
