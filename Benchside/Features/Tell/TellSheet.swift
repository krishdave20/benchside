import SwiftUI

extension View {
    /// Opens the sheet on a shake, unless something is in the way.
    func opensOnShake(isAsking: Bool) -> some View { modifier(OpensOnShake(isAsking: isAsking)) }
}

private struct OpensOnShake: ViewModifier {
    let isAsking: Bool
    @State private var isOpen = false
    @AppStorage(ShakeRule.key) private var isOn = true
    @Environment(UndoDesk.self) private var undo: UndoDesk?

    func body(content: Content) -> some View {
        content
            .onReceive(NotificationCenter.default.publisher(for: .phoneWasShaken)) { _ in
                let rule = ShakeRule(
                    isOn: isOn, isAllowedByPhone: UIAccessibility.isShakeToUndoEnabled, isCovered: FrontScreen.isCovered,
                    hasWriting: FrontScreen.hasWriting, isAsking: isAsking)
                guard rule.opens else { return }
                undo?.isHeld = true
                isOpen = true
            }
            .sheet(isPresented: $isOpen, onDismiss: { undo?.isHeld = false }) { TellSheet() }
            .sensoryFeedback(.impact, trigger: isOpen) { _, opened in opened }
    }
}

/// What opens on a shake.
struct TellSheet: View {
    @Environment(\.dismiss) private var dismiss

    var body: some View {
        NavigationStack {
            SettingsScroll(title: "tell.shaken") { TellRows(close: { dismiss() }) }
                .buttonStyle(PressStyle())
                .toolbar {
                    ToolbarItem(placement: .cancellationAction) { Button(Copy.text("tell.close")) { dismiss() } }
                }
        }
        .tint(Look.accent)
        .presentationDetents([.medium, .large])
    }
}

/// The same three things on the sheet and in Settings, so nobody has to shake a phone.
struct TellRows: View {
    /// Closes the sheet after an undo or a note. Settings stays where it is.
    var close: () -> Void = {}
    @State private var isWriting = false
    @State private var written = 0
    @Environment(UndoDesk.self) private var undo: UndoDesk?
    @Environment(SessionLog.self) private var log

    var body: some View {
        RuledRows(items: undo?.last == nil ? [Row.note, .report] : Row.allCases) { row in
            switch row {
            case .undo:
                Button {
                    undo?.undoLast()
                    close()
                } label: {
                    // Says what comes back, such as "Undo: Kan deleted".
                    InkRow(title: Copy.text("tell.undo", undo?.last?.words ?? ""), symbol: "arrow.uturn.backward", inset: 4)
                }
            case .note:
                Button {
                    written = log.notes.count
                    isWriting = true
                } label: { InkRow(title: Copy.text("tell.note"), symbol: "square.and.pencil", inset: 4) }
            case .report:
                NavigationLink { ReportPage() } label: {
                    InkRow(title: Copy.text("tell.report"), symbol: "ladybug", inset: 4)
                }
            }
        }
        // Closed without a note, the sheet is still there for the other two.
        .sheet(isPresented: $isWriting, onDismiss: { if log.notes.count > written { close() } }) { NoteSheet() }
    }

    private enum Row: CaseIterable, Identifiable {
        case undo, note, report
        var id: Self { self }
    }
}

/// In Settings: the switch, and the same rows by touch.
struct TellPage: View {
    @AppStorage(ShakeRule.key) private var isOn = true

    var body: some View {
        SettingsScroll(title: "settings.tell") {
            TellRows()
            Toggle(isOn: $isOn) {
                VStack(alignment: .leading, spacing: 2) {
                    Text(Copy.text("tell.shake"))
                    Text(Copy.text("tell.shake.detail")).font(.subheadline).foregroundStyle(Look.faintInk)
                }
            }
            .tint(Look.accent)
            .sketchCard()
        }
    }
}
