import SwiftUI

/// Which answer of a calculator is already in the Notebook, so that the same one is never written
/// down twice in a row. No views, so tests reach it.
struct NotebookMark: Hashable, Codable, Sendable {
    private var last: LoggedCalculation?

    func holds(_ answer: LoggedCalculation) -> Bool { last == answer }

    /// Call when somebody has finished with an answer. It goes into the running session, and
    /// nowhere if there is none.
    @MainActor @discardableResult
    mutating func finish(_ answer: LoggedCalculation?, in log: SessionLog) -> Bool {
        guard let answer, answer != last, log.add(.calculation(answer)) else { return false }
        last = answer
        return true
    }

    /// "Keep this", which works outside a session too.
    @MainActor @discardableResult
    mutating func keep(_ answer: LoggedCalculation, in log: SessionLog) -> Bool {
        guard answer != last, log.keep(answer) else { return false }
        last = answer
        return true
    }
}

extension View {
    /// Writes an answer into the running session once it is finished: nobody is typing and it has
    /// stood for a moment, or its page or the app is left. `answer` is nil until there is one.
    func recordsAnswer(_ answer: LoggedCalculation?, isTyping: Bool = false, kept: Binding<NotebookMark>) -> some View {
        modifier(RecordsAnswer(answer: answer, isTyping: isTyping, kept: kept))
    }
}

extension EnvironmentValues {
    /// Gets the answer when a calculator that was opened for something, such as a step, is left.
    @Entry var workedOut: (@MainActor @Sendable (LoggedCalculation) -> Void)?
}

private struct RecordsAnswer: ViewModifier {
    /// Long enough to put a wrong unit right first. This app's own choice.
    private static let settling = Duration.seconds(3)

    let answer: LoggedCalculation?
    let isTyping: Bool
    @Binding var kept: NotebookMark
    @Environment(SessionLog.self) private var log
    @Environment(\.scenePhase) private var scenePhase
    @Environment(\.workedOut) private var workedOut

    /// Any change to one of these starts the wait again.
    private struct Moment: Equatable {
        let answer: LoggedCalculation?
        let isTyping: Bool
        let isInSession: Bool
    }

    func body(content: Content) -> some View {
        content
            .task(id: Moment(answer: answer, isTyping: isTyping, isInSession: log.isInSession)) {
                guard answer != nil, !isTyping, log.isInSession else { return }
                try? await Task.sleep(for: Self.settling)
                if !Task.isCancelled { kept.finish(answer, in: log) }
            }
            .onChange(of: scenePhase) { _, phase in if phase == .background { kept.finish(answer, in: log) } }
            .onDisappear {
                kept.finish(answer, in: log)
                if let answer { workedOut?(answer) }
            }
    }
}

/// Under an answer: that it is in the Notebook, or outside a session a way to put it there.
struct KeepLine: View {
    let answer: LoggedCalculation
    @Binding var kept: NotebookMark
    @Environment(SessionLog.self) private var log

    var body: some View {
        Group {
            if kept.holds(answer) {
                if log.isNotSaved {
                    LogNotice()
                } else {
                    Label(Copy.text("calc.kept"), systemImage: "checkmark").foregroundStyle(Look.faintInk).frame(minHeight: 44)
                }
            } else if !log.isInSession {
                Button {
                    if kept.keep(answer, in: log), !log.isNotSaved {
                        AccessibilityNotification.Announcement(Copy.text("calc.kept")).post()
                    }
                } label: {
                    Label(Copy.text("calc.keep"), systemImage: "square.and.arrow.down")
                        .foregroundStyle(Look.accent)
                        .frame(minWidth: 44, minHeight: 44)
                        .contentShape(Rectangle())
                }
                .buttonStyle(.plain)
            }
        }
        .font(.system(.subheadline, design: .rounded, weight: .semibold))
        .frame(maxWidth: .infinity, alignment: .center)
    }
}
