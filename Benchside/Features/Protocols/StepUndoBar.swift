import SwiftUI

/// Offers Undo for a few seconds after a step is deleted. The same look and timing as in the
/// Notebook.
struct StepUndoBar<Step: Identifiable & Hashable>: View where Step.ID == UUID {
    @Binding var removed: RemovedStep<Step>?
    @Binding var steps: [Step]
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @Environment(\.accessibilityVoiceOverEnabled) private var hasVoiceOver

    var body: some View {
        VStack(spacing: 0) {
            if let removed {
                HStack {
                    Text(words(removed)).font(.body.weight(.semibold))
                    Spacer()
                    Button(Copy.text("protocol.undo")) {
                        removed.putBack(into: &steps)
                        self.removed = nil
                    }
                    .buttonStyle(InkButtonStyle(isProminent: true))
                }
                .sketchCard()
                .foregroundStyle(Look.ink)
                .transition(reduceMotion ? .opacity : .move(edge: .bottom).combined(with: .opacity))
            }
        }
        .animation(reduceMotion ? nil : .snappy, value: removed)
        // Starts again for each deletion, so the newest one always gets its full time.
        .task(id: removed?.id) {
            guard let removed else { return }
            AccessibilityNotification.Announcement(words(removed)).post()
            try? await Task.sleep(for: .seconds(hasVoiceOver ? 20 : 6))
            if !Task.isCancelled { self.removed = nil }
        }
    }

    private func words(_ removed: RemovedStep<Step>) -> String {
        Copy.text("protocol.step.deleted", String(removed.index + 1))
    }
}
