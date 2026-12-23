import SwiftUI

/// Something that was just deleted, and how to get it back.
struct UndoOffer: Identifiable {
    let id = UUID()
    /// Such as "Kan deleted".
    let words: String
    let undo: @MainActor () -> Void
    /// What often comes next, such as the new bottle after an empty one.
    var next: Next?

    struct Next {
        let words: String
        let act: @MainActor () -> Void
    }
}

extension View {
    /// Shows a bar with Undo for a few seconds. It never covers the list, because the list makes
    /// room for it.
    func offersUndo(_ offer: Binding<UndoOffer?>) -> some View { modifier(UndoBarFor(offer: offer)) }
}

private struct UndoBarFor: ViewModifier {
    @Binding var offer: UndoOffer?
    @State private var bar = UUID()
    @Environment(UndoDesk.self) private var desk: UndoDesk?
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @Environment(\.accessibilityVoiceOverEnabled) private var hasVoiceOver

    func body(content: Content) -> some View {
        content
            .safeAreaInset(edge: .bottom) {
                if let offer { bar(offer).transition(reduceMotion ? .opacity : .move(edge: .bottom).combined(with: .opacity)) }
            }
            .animation(reduceMotion ? nil : .snappy, value: offer?.id)
            // Starts again for each deletion, so the newest one always gets its full time.
            .task(id: offer?.id) {
                guard let offer else { desk?.withdraw(from: bar); return }
                desk?.show(offer.words, from: bar) {
                    offer.undo()
                    self.offer = nil
                }
                AccessibilityNotification.Announcement(offer.words).post()
                try? await Task.sleep(for: .seconds(hasVoiceOver ? 20 : offer.next == nil ? 6 : 12))
                await desk?.waitWhileHeld()
                if !Task.isCancelled { self.offer = nil }
            }
            .onDisappear { desk?.withdraw(from: bar) }
    }

    private func bar(_ offer: UndoOffer) -> some View {
        VStack(alignment: .leading, spacing: 10) {
            HStack {
                Text(offer.words).font(.body.weight(.semibold))
                Spacer()
                Button(Copy.text("undo")) {
                    offer.undo()
                    self.offer = nil
                }
                .buttonStyle(InkButtonStyle(isProminent: true))
            }
            if let next = offer.next {
                Button {
                    next.act()
                    self.offer = nil
                } label: { Text(next.words).frame(maxWidth: .infinity) }
                    .buttonStyle(InkButtonStyle())
            }
        }
        .sketchCard()
        .padding(.horizontal, 16)
        .padding(.bottom, 8)
        .foregroundStyle(Look.ink)
    }
}
