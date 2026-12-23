import EventKit
import SwiftUI

extension View {
    /// Reads the calendars again when they change and when the app comes back to the front.
    func followsCalendars() -> some View { modifier(FollowsCalendars()) }
}

private struct FollowsCalendars: ViewModifier {
    @State private var changes = 0
    @Environment(CalendarBook.self) private var book
    @Environment(\.scenePhase) private var scenePhase

    func body(content: Content) -> some View {
        content
            .onReceive(NotificationCenter.default.publisher(for: .EKEventStoreChanged).receive(on: DispatchQueue.main)) { _ in
                changes += 1
            }
            .onChange(of: scenePhase) { _, phase in if phase == .active { changes += 1 } }
            // One sync sends many of these. Each new one starts the wait again, so they are read once.
            .task(id: changes) {
                try? await Task.sleep(for: .milliseconds(300))
                if !Task.isCancelled { await book.refresh() }
            }
    }
}
