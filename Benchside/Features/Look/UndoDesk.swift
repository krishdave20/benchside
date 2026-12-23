import Foundation
import Observation

/// What can be undone right now, whichever screen offers it. A bar with Undo puts its offer here
/// while it shows, so the sheet that opens on a shake can offer the same.
@MainActor @Observable final class UndoDesk {
    struct Offer: Identifiable {
        /// Which bar it came from.
        let id: UUID
        let words: String
        let undo: @MainActor () -> Void
    }

    private var offers: [Offer] = []
    /// While true, the time on every bar stands still. Undo must not run out while someone reads about it.
    var isHeld = false

    /// The newest.
    var last: Offer? { offers.last }

    /// A bar has one offer at a time, so a new one takes the place of the old.
    func show(_ words: String, from bar: UUID, undo: @escaping @MainActor () -> Void) {
        withdraw(from: bar)
        offers.append(Offer(id: bar, words: words, undo: undo))
    }

    func withdraw(from bar: UUID) { offers.removeAll { $0.id == bar } }

    func undoLast() {
        guard let last else { return }
        withdraw(from: last.id)
        last.undo()
    }

    func waitWhileHeld() async {
        while isHeld, !Task.isCancelled { try? await Task.sleep(for: .seconds(0.3)) }
    }
}
