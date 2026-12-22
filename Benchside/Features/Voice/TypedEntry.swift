import SwiftUI

/// The same commands by keyboard, for a quiet room or a phone that cannot listen.
struct TypedEntry: View {
    let flow: VoiceFlow
    @State private var text = ""
    @FocusState private var isFocused: Bool

    var body: some View {
        HStack(spacing: 8) {
            TextField(Copy.text("listen.type.placeholder"), text: $text)
                .padding(.horizontal, 16)
                .frame(minHeight: 52)
                .background(Color(.secondarySystemGroupedBackground), in: .rect(cornerRadius: 16))
                .submitLabel(.send)
                .textInputAutocapitalization(.never)
                // Autocorrect turns "amp" and "kan" into ordinary words.
                .autocorrectionDisabled()
                .focused($isFocused)
                .onSubmit(send)
                .accessibilityLabel(Copy.text("listen.type.label"))
            if !text.isEmpty {
                Button(action: send) {
                    Image(systemName: "arrow.up.circle.fill")
                        .font(.largeTitle)
                        .frame(minWidth: 52, minHeight: 52)
                }
                .accessibilityLabel(Copy.text("listen.type.send"))
            }
        }
        .onChange(of: isFocused) { _, focused in
            if focused { flow.typingStarted() }
        }
    }

    private func send() {
        flow.submit(typed: text)
        text = ""
        isFocused = false
    }
}
