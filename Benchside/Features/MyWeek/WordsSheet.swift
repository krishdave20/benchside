import SwiftUI

/// Something to write or change, and what to do with the words.
struct WordsRequest: Identifiable {
    let id = UUID()
    let title: String
    /// Shown above the page, such as the question that is being answered.
    var about: String?
    var words = ""
    /// Saving a blank page takes the old words away.
    var allowsBlank = false
    /// For a list that several can be pasted into at once.
    var list: PasteJob?
    var pasted: @MainActor (UndoOffer?) -> Void = { _ in }
    let save: @MainActor (String) -> Void
}

/// One page to write on, for a question, an answer or a talking point.
struct WordsSheet: View {
    let request: WordsRequest
    @State private var words: String
    @FocusState private var isFocused: Bool
    @Environment(\.dismiss) private var dismiss

    init(_ request: WordsRequest) {
        self.request = request
        _words = State(initialValue: request.words)
    }

    private var canSave: Bool { request.allowsBlank || !words.isBlank }

    var body: some View {
        NavigationStack {
            VStack(alignment: .leading, spacing: 14) {
                if let about = request.about {
                    ScrollView { Text(about).font(.headline).frame(maxWidth: .infinity, alignment: .leading) }
                        .frame(maxHeight: 110)
                        .fixedSize(horizontal: false, vertical: true)
                }
                TextEditor(text: $words)
                    .font(.title3)
                    .scrollContentBackground(.hidden)
                    .focused($isFocused)
                    .padding(12)
                    .background(Look.card, in: SketchBox())
                    .overlay { SketchBox().stroke(Look.ink, lineWidth: Look.line) }
                    .accessibilityLabel(request.title)
            }
            .padding(16)
            .background { PageBackground() }
            .foregroundStyle(Look.ink)
            .navigationTitle(request.title)
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) { Button(Copy.text("note.close")) { dismiss() } }
            }
            .safeAreaInset(edge: .bottom) {
                VStack(spacing: 4) {
                    if let list = request.list, words.isBlank {
                        PasteLink(job: list) { offer in
                            request.pasted(offer)
                            dismiss()
                        }
                    }
                    Button {
                        request.save(words)
                        dismiss()
                    } label: { Text(Copy.text("note.save")).frame(maxWidth: .infinity) }
                        .buttonStyle(InkButtonStyle(isProminent: true))
                        .disabled(!canSave)
                        .opacity(canSave ? 1 : 0.5)
                }
                .padding([.horizontal, .bottom], 16)
            }
        }
        .tint(Look.accent)
        // A swipe must not throw away what was typed. Close still does.
        .interactiveDismissDisabled(words != request.words)
        .onAppear { isFocused = true }
    }
}

extension View {
    func asksForWords(_ request: Binding<WordsRequest?>) -> some View { sheet(item: request) { WordsSheet($0) } }
}
