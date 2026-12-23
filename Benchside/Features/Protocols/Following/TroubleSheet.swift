import SwiftUI

/// "Something went wrong": a note in the person's own words, with or without doing the step again.
struct TroubleSheet: View {
    let id: UUID
    @Environment(ProtocolDesk.self) private var desk
    @Environment(\.dismiss) private var dismiss
    @State private var note = ""
    @FocusState private var isTyping: Bool

    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(alignment: .leading, spacing: 18) {
                    Text(Copy.text("protocol.run.trouble.hint")).foregroundStyle(Look.faintInk)
                    TextField("", text: $note, axis: .vertical)
                        .lineLimit(3...10)
                        .font(.title3)
                        .padding(.vertical, 12)
                        .focused($isTyping)
                        .inkField(isFocused: isTyping)
                        .accessibilityLabel(Copy.text("protocol.run.trouble.note"))
                    Button {
                        try? desk.note(id, note)
                        dismiss()
                    } label: { Text(Copy.text("protocol.run.trouble.save")).frame(maxWidth: .infinity) }
                        .buttonStyle(InkButtonStyle(isProminent: true))
                        .disabled(note.isBlank)
                        .opacity(note.isBlank ? 0.5 : 1)
                    // Works without a note, since stopping to type may be the last thing on their mind.
                    Button {
                        if !note.isBlank { try? desk.note(id, note) }
                        try? desk.redo(id)
                        dismiss()
                    } label: { Text(Copy.text("protocol.run.trouble.redo")).frame(maxWidth: .infinity) }
                        .buttonStyle(InkButtonStyle())
                }
                .padding(20)
            }
            .background { PageBackground() }
            .foregroundStyle(Look.ink)
            .navigationTitle(Copy.text("protocol.run.trouble"))
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) { Button(Copy.text("protocol.cancel")) { dismiss() } }
            }
        }
        .tint(Look.accent)
        .interactiveDismissDisabled(!note.isBlank)
        .onAppear { isTyping = true }
    }
}
