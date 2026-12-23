import SwiftUI

/// The form for one location: a name, and what it is inside if anything.
struct LocationEditor: View {
    @State var draft: LocationDraft
    var saved: (Location) -> Void = { _ in }

    @Environment(LocationBook.self) private var book
    @Environment(\.dismiss) private var dismiss
    @FocusState private var isNaming: Bool
    @State private var problem: LocationDraft.Problem?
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
        .sensoryFeedback(.warning, trigger: problem) { _, new in new != nil }
    }

    private func field(_ name: String, hint: String, @ViewBuilder content: () -> some View) -> some View {
        VStack(alignment: .leading, spacing: 6) {
            Text(Copy.text(name)).font(.headline).accessibilityHidden(true)
            content()
            Text(Copy.text(hint)).font(.footnote).foregroundStyle(Look.faintInk)
        }
    }

    private func save() {
        do {
            let location = try draft.location(in: book.list)
            book.put(location)
            dismiss()
            saved(location)
        } catch {
            problem = error as? LocationDraft.Problem
            if let problem { AccessibilityNotification.Announcement(text.problem(problem)).post() }
        }
    }
}
