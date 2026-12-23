import SwiftUI

/// The form for one location: a name, and what it is inside if anything.
struct LocationEditor: View {
    @State var draft: LocationDraft
    var saved: (Location) -> Void = { _ in }
    /// Gets the undo after a whole list was pasted. Without it there is no way to paste one.
    var pasted: ((UndoOffer?) -> Void)?

    @Environment(LocationBook.self) private var book
    @Environment(\.dismiss) private var dismiss
    @FocusState private var isNaming: Bool
    @State private var problem: LocationDraft.Problem?
    @AppStorage(SizeField.lastKey) private var lastSize = ""
    private let text = LocationText()

    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(alignment: .leading, spacing: 18) {
                    VStack(alignment: .leading, spacing: 16) {
                        field("place.name", hint: "place.name.hint") {
                            TextField("", text: $draft.name)
                                .submitLabel(.done)
                                .focused($isNaming)
                                .inkField(isFocused: isNaming)
                                .accessibilityLabel(Copy.text("place.name"))
                        }
                        field("place.inside", hint: "place.inside.hint") {
                            LocationField(
                                selection: draft.inside, title: "place.inside", none: "place.inside.none",
                                pickerTitle: "place.inside.title", placing: draft.id
                            ) { draft.inside = $0 }
                        }
                        field("place.kind", hint: "place.kind.hint") { KindField(kind: $draft.kind) }
                        if draft.kind?.hasSpots == true {
                            field("place.size", hint: "place.size.hint") { SizeField(grid: $draft.grid) }
                        }
                    }
                    .sketchCard()
                    if let problem {
                        Label(text.problem(problem), systemImage: "exclamationmark.triangle.fill")
                            .font(.headline)
                            .symbolRenderingMode(.multicolor)
                            .sketchCard()
                    }
                    Button(action: save) { Text(Copy.text("place.save")).frame(maxWidth: .infinity) }
                        .buttonStyle(InkButtonStyle(isProminent: true))
                    if let pasted, draft.isNew, draft.name.isBlank {
                        PasteLink(job: .locations(book)) { offer in
                            pasted(offer)
                            dismiss()
                        }
                    }
                }
                .padding(20)
            }
            .scrollDismissesKeyboard(.interactively)
            .placeList(title: Copy.text(draft.isNew ? "place.new" : "place.edit"))
            .toolbar {
                ToolbarItem(placement: .cancellationAction) { Button(Copy.text("place.cancel")) { dismiss() } }
            }
        }
        .tint(Look.accent)
        .onChange(of: draft) { problem = nil }
        .buzzes(.warning, trigger: problem) { _, new in new != nil }
    }

    private func field(_ name: String, hint: String, @ViewBuilder content: () -> some View) -> some View {
        VStack(alignment: .leading, spacing: 6) {
            Text(Copy.text(name)).font(.headline).accessibilityHidden(true)
            content()
            Text(Copy.text(hint)).font(.footnote).foregroundStyle(Look.faintInk)
        }
    }

    private func save() {
        problem = draft.save(in: book, lastSize: &lastSize) { location in
            dismiss()
            saved(location)
        }
    }
}

extension LocationDraft {
    /// Saves it and calls `done`, or gives back what is wrong and says it to VoiceOver.
    @MainActor func save(in book: LocationBook, lastSize: inout String, done: (Location) -> Void) -> Problem? {
        do {
            let location = try location(in: book.list, filled: Set(book.filled(in: id).keys))
            book.put(location)
            if let grid = location.grid { lastSize = grid.text }
            done(location)
            return nil
        } catch {
            let problem = error as? Problem
            if let problem { AccessibilityNotification.Announcement(LocationText().problem(problem)).post() }
            return problem
        }
    }
}
