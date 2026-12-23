import SwiftUI

/// One thing on the screen at a time, in type that can be read across a table.
struct OneAtATime<Page: View, Extra: View>: View {
    let title: String
    let count: Int
    @Binding var index: Int
    @ViewBuilder let page: (Int) -> Page
    /// Buttons above Back and Next.
    @ViewBuilder let extra: (Int) -> Extra
    @State private var stayedOnBefore = false
    @Environment(\.dismiss) private var dismiss

    var body: some View {
        NavigationStack {
            Group {
                if (0..<count).contains(index) {
                    ScrollView {
                        page(index).frame(maxWidth: .infinity, alignment: .leading).padding(24)
                    }
                    // A new page starts at its top.
                    .id(index)
                }
            }
            .frame(maxWidth: .infinity, maxHeight: .infinity)
            .background { PageBackground() }
            .foregroundStyle(Look.ink)
            .safeAreaInset(edge: .bottom) { controls }
            .navigationTitle(title)
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) { Button(Copy.text("note.close")) { dismiss() } }
            }
        }
        .tint(Look.accent)
        // Nobody wants the screen to go dark in the middle of a sentence.
        .onAppear {
            stayedOnBefore = UIApplication.shared.isIdleTimerDisabled
            UIApplication.shared.isIdleTimerDisabled = true
        }
        .onDisappear { UIApplication.shared.isIdleTimerDisabled = stayedOnBefore }
    }

    private var controls: some View {
        VStack(spacing: 12) {
            if (0..<count).contains(index) { extra(index) }
            Text(place).font(Look.number(.headline)).monospacedDigit()
            HStack(spacing: 12) {
                step(-1, "week.back", "chevron.backward")
                step(1, "week.next", "chevron.forward")
            }
        }
        .padding(16)
        .background { Look.page.ignoresSafeArea() }
    }

    private var place: String { Copy.text("week.place", String(index + 1), String(count)) }

    private func step(_ change: Int, _ key: String, _ symbol: String) -> some View {
        let isPossible = (0..<count).contains(index + change)
        return Button {
            index += change
            AccessibilityNotification.ScreenChanged().post()
        } label: {
            Label(Copy.text(key), systemImage: symbol).frame(maxWidth: .infinity)
        }
        .buttonStyle(InkButtonStyle(isProminent: change > 0))
        .environment(\.atBench, true)
        .disabled(!isPossible)
        .opacity(isPossible ? 1 : 0.4)
    }
}
