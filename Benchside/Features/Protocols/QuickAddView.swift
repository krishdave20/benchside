import SwiftUI

/// The one place to add a protocol: paste, type or open the steps, then check them on the next
/// screen. Any later way in only has to make a `ProtocolDraft` for that same screen.
struct QuickAddView: View {
    /// A file from the share sheet. It goes straight to the check screen.
    var arrival: ProtocolInbox.Arrival?
    /// The row of the guide this is a version of. Its name, field and source are filled in.
    var entry: GuideEntry?
    /// Gets the ID of the protocol once it is saved.
    let saved: (UUID) -> Void
    @Environment(\.dismiss) private var dismiss
    @State private var source = ""
    @State private var fileName: String?
    @State private var draft: ProtocolDraft?
    @State private var shared: ProtocolContent?
    @State private var problem: String?
    @State private var emptyPages: [Int] = []
    @State private var isReading = false
    @State private var hasArrived = false
    @State private var isPickingFile = false
    @State private var isAskingToDiscard = false
    @State private var isNaming = false
    @State private var newName = ""
    @State private var guideName = ""
    @State private var guideSource = ""
    @State private var isFilledIn = false
    @Environment(ItemKeeper<SavedProtocol>.self) private var library
    @Environment(StarterShelf.self) private var shelf
    @Environment(ProfileKeeper.self) private var keeper
    @FocusState private var isTyping: Bool

    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(alignment: .leading, spacing: 16) {
                    if let entry { filledIn(entry) }
                    Text(Copy.text("protocol.paste.hint")).foregroundStyle(Look.faintInk)
                    editor
                    // Side by side if they fit, and stacked if the text is large.
                    ViewThatFits(in: .horizontal) {
                        HStack(spacing: 12) { sources }
                        VStack(alignment: .leading, spacing: 12) { sources }
                    }
                    if isReading { ProgressView(Copy.text("protocol.file.reading")).frame(minHeight: 44) }
                    if let problem { ProblemLabel(text: problem).sketchCard() }
                    Button(action: check) { Text(Copy.text("protocol.paste.check")).frame(maxWidth: .infinity) }
                        .buttonStyle(InkButtonStyle(isProminent: true))
                    if source.isBlank {
                        Button {
                            if newName.isBlank { newName = guideName }
                            isNaming = true
                        } label: {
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
                        if shelf.isGuideHidden {
                            Button {
                                shelf.setGuideHidden(false)
                                dismiss()
                            } label: {
                                Text(Copy.text("guide.showAgain")).underline().frame(maxWidth: .infinity, minHeight: 44)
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
                StepCheckView(draft: draft, name: guideName.nilIfBlank ?? draft.name ?? fileName ?? "", emptyPages: emptyPages) {
                    finish($0)
                }
            }
            .navigationDestination(item: $shared) { content in
                SharedCheckView(content: content, name: guideName.nilIfBlank) { finish($0) }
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
        .fileImporter(isPresented: $isPickingFile, allowedContentTypes: ProtocolTextFile.types, onCompletion: open)
        .onChange(of: source) {
            problem = nil
            if source.isBlank { emptyPages = [] }
        }
        .onAppear {
            if let entry, !isFilledIn {
                isFilledIn = true
                guideName = entry.name
                guideSource = entry.sources.joined(separator: "\n")
            }
            // Also called on the way back from the check screen, and once is enough.
            guard let arrival, !hasArrived else { return }
            hasArrived = true
            add(arrival)
        }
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

    /// What the guide already knows. The steps are still the person's to bring.
    private func filledIn(_ entry: GuideEntry) -> some View {
        VStack(alignment: .leading, spacing: 10) {
            Text(entry.fields.map(AccountText().field).formatted(.list(type: .and)))
                .font(.subheadline).foregroundStyle(Look.faintInk)
            Text(Copy.text("protocol.name")).font(.headline).accessibilityHidden(true)
            TextField(Copy.text("protocol.name"), text: $guideName, axis: .vertical).inkField()
            Text(Copy.text("guide.source")).font(.headline).accessibilityHidden(true)
            TextField(Copy.text("guide.source"), text: $guideSource, axis: .vertical).inkField()
        }
        .sketchCard()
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
        guard let url = try? result.get() else { return show("protocol.file.unreadable") }
        isReading = true
        Task {
            // Away from the main thread, since a long PDF takes a moment.
            let arrival = await Task.detached { ProtocolInbox.read(url) }.value
            isReading = false
            add(arrival)
        }
    }

    /// With nothing typed yet there is nothing to mix it with, so the steps come up at once.
    private func add(_ arrival: ProtocolInbox.Arrival) {
        switch arrival.content {
        case .success(let opened) where opened.shared != nil: shared = opened.shared
        case .success(let opened):
            let isAlone = source.isBlank
            if isAlone { (fileName, emptyPages) = (arrival.name, []) }
            emptyPages += opened.emptyPages
            add(opened.text)
            if isAlone { check() }
        case .failure(.protocolFile(let error)): show(text: ProtocolFileText().words(error))
        case .failure(let problem): show(words(problem))
        }
    }

    private func words(_ problem: ProtocolTextFile.Problem) -> String {
        switch problem {
        case .tooLarge: "protocol.file.tooLarge"
        case .notText: "protocol.file.notText"
        case .unreadable: "protocol.file.unreadable"
        case .wordFile: "protocol.file.word"
        case .pdfTooLarge: "protocol.file.pdfTooLarge"
        case .tooManyPages: "protocol.file.tooManyPages"
        case .locked: "protocol.file.locked"
        case .noTextInPDF: "protocol.file.pictures"
        // It has words of its own, with the place in them.
        case .protocolFile: "share.bad"
        }
    }

    private func createBlank() {
        // Only a blank name can be refused, and then nothing is added.
        guard let id = try? library.add(ProtocolContent(name: newName.trimmed)) else { return }
        finish(id)
    }

    private func finish(_ id: UUID) {
        if let entry { library.link(id, to: entry, source: guideSource) }
        saved(id)
        dismiss()
    }

    private func check() {
        isTyping = false
        let read = ProtocolDraft(source)
        if read.steps.isEmpty { show("protocol.paste.empty") } else { draft = read }
    }

    private func show(_ key: String) { show(text: Copy.text(key)) }

    private func show(text: String) {
        // After the change to `source` has been seen, which clears the last problem.
        Task { @MainActor in
            problem = text
            AccessibilityNotification.Announcement(text).post()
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
