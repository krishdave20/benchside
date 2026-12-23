import SwiftUI

extension View {
    /// Asks before a whole session goes, and says what goes with it.
    func askToDelete(_ session: Binding<Session?>, then: @escaping () -> Void = {}) -> some View {
        modifier(AskToDelete(session: session, then: then))
    }

    /// Offers Undo for a few seconds after something is deleted.
    func undoBar() -> some View { modifier(UndoBar()) }
}

private struct AskToDelete: ViewModifier {
    @Binding var session: Session?
    let then: () -> Void
    @Environment(SessionLog.self) private var log

    func body(content: Content) -> some View {
        content.confirmationDialog(
            Copy.text("session.delete.title"),
            isPresented: Binding(get: { session != nil }, set: { if !$0 { session = nil } }),
            titleVisibility: .visible, presenting: session
        ) { session in
            Button(Copy.text("session.delete"), role: .destructive) {
                log.removeSession(session.id)
                then()
            }
            Button(Copy.text("session.delete.keep"), role: .cancel) {}
        } message: { session in
            Text(message(session))
        }
    }

    private func message(_ session: Session) -> String {
        let count = session.entries.count
        let entries = count == 0 ? Copy.text("session.nothing") : SessionText().count("session.delete.entries", count)
        return session.isEnded ? entries : "\(entries) \(Copy.text("session.delete.running"))"
    }
}

private struct UndoBar: ViewModifier {
    @State private var bar = UUID()
    @Environment(SessionLog.self) private var log
    @Environment(UndoDesk.self) private var desk: UndoDesk?
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @Environment(\.accessibilityVoiceOverEnabled) private var hasVoiceOver

    func body(content: Content) -> some View {
        content
            .safeAreaInset(edge: .bottom) {
                if let removed = log.removed {
                    bar(removed).transition(reduceMotion ? .opacity : .move(edge: .bottom).combined(with: .opacity))
                }
            }
            .animation(reduceMotion ? nil : .snappy, value: log.removed)
            // Starts again for each deletion, so the newest one always gets its full time.
            .task(id: log.removed?.id) {
                guard let removed = log.removed else { desk?.withdraw(from: bar); return }
                desk?.show(words(removed), from: bar) { log.undoRemove() }
                AccessibilityNotification.Announcement(words(removed)).post()
                try? await Task.sleep(for: .seconds(hasVoiceOver ? 20 : 6))
                await desk?.waitWhileHeld()
                if !Task.isCancelled { log.forgetRemoved(removed.id) }
            }
            .onDisappear { desk?.withdraw(from: bar) }
    }

    private func bar(_ removed: SessionLog.Removed) -> some View {
        HStack {
            Text(words(removed)).font(.body.weight(.semibold))
            Spacer()
            Button(Copy.text("entry.undo")) { log.undoRemove() }.buttonStyle(InkButtonStyle(isProminent: true))
        }
        .sketchCard()
        .padding(.horizontal, 16)
        .padding(.bottom, 8)
        .foregroundStyle(Look.ink)
    }

    private func words(_ removed: SessionLog.Removed) -> String {
        switch removed.what {
        case .session: Copy.text("deleted.session")
        case .note: Copy.text("deleted.note")
        case .entry(let entry, _): Copy.text(entry.entry.isNote ? "deleted.note" : "deleted.entry")
        }
    }
}
