import SwiftUI

/// The frame the plan's sheets share.
struct PlanSheet<Content: View>: View {
    let title: String
    var done: () -> Bool = { true }
    @ViewBuilder let content: Content
    @Environment(\.dismiss) private var dismiss

    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(alignment: .leading, spacing: 16) { content }
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .padding(20)
            }
            .scrollDismissesKeyboard(.interactively)
            .background { PageBackground() }
            .foregroundStyle(Look.ink)
            .navigationTitle(title)
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .confirmationAction) {
                    Button(Copy.text("protocol.done")) { if done() { dismiss() } }
                }
            }
        }
        .tint(Look.accent)
    }
}

struct PlanPicker: View {
    @Environment(DayBook.self) private var book

    var body: some View {
        PlanSheet(title: Copy.text("plan.pick.title")) {
            InkSheet(items: book.choices) { item in
                let isOn = book.plan.items.contains { $0.id == item.id }
                Button { book.change { $0.toggle(item.id) } } label: {
                    HStack(spacing: 16) {
                        Image(systemName: isOn ? "checkmark.circle.fill" : "circle").font(.title2).foregroundStyle(Look.accent)
                        VStack(alignment: .leading, spacing: 2) {
                            Text(item.content.name).font(Look.title(.headline))
                            Text(ProtocolText().stepCount(item.content.steps.count)).font(.subheadline).foregroundStyle(Look.faintInk)
                        }
                        .multilineTextAlignment(.leading)
                        Spacer(minLength: 0)
                    }
                    .padding(.horizontal, 20)
                    .frame(minHeight: 70)
                    .contentShape(Rectangle())
                }
                .buttonStyle(.plain)
                .accessibilityAddTraits(isOn ? .isSelected : [])
                .sensoryFeedback(.selection, trigger: isOn)
            }
        }
    }
}

/// Asks how long each step takes, and whether it needs hands. Times written in the protocol are
/// shown and stay as they are.
struct StepTimesView: View {
    let id: UUID
    @Environment(DayBook.self) private var book
    @State private var typed: [UUID: String] = [:]
    @State private var problem: UUID?
    @FocusState private var focus: UUID?

    var body: some View {
        let steps = book.day(at: .now).rows.first { $0.id == id }?.steps ?? []
        PlanSheet(title: Copy.text("plan.times.title"), done: { save(steps) }) {
            Text(Copy.text("plan.times.hint")).foregroundStyle(Look.faintInk)
            ForEach(steps) { step in
                VStack(alignment: .leading, spacing: 12) {
                    Text(step.name).font(.headline)
                    time(step)
                    Picker(Copy.text("plan.times.kind"), selection: isHandsOn(step)) {
                        Text(Copy.text("plan.times.hands")).tag(true)
                        Text(Copy.text("plan.times.wait")).tag(false)
                    }
                    .pickerStyle(.segmented)
                    if problem == step.id { ProblemLabel(text: Copy.text("plan.times.bad")) }
                }
                .sketchCard()
            }
        }
        // Closing by swiping would lose a number that cannot be read, without saying so.
        .interactiveDismissDisabled()
        .sensoryFeedback(.warning, trigger: problem) { _, new in new != nil }
    }

    @ViewBuilder private func time(_ step: ProtocolStep) -> some View {
        let timing = book.plan.timing(step)
        if timing.isWritten, let timer = step.timer {
            let fact = ProtocolText().timer(timer)
            Text(Copy.text("plan.times.written", fact.screen)).font(Look.number(.subheadline))
                .accessibilityLabel(Copy.text("plan.times.written", fact.spoken))
        } else {
            TextField(
                "", text: Binding { typed[step.id] ?? timing.seconds.map(Self.minutes) ?? "" } set: { typed[step.id] = $0 },
                prompt: Text(Copy.text("plan.times.minutes")).foregroundStyle(Look.faintInk)
            )
            .font(Look.number(.title3))
            .monospacedDigit()
            .keyboardType(.decimalPad)
            .focused($focus, equals: step.id)
            .inkField(isFocused: focus == step.id)
            .accessibilityLabel(Copy.text("plan.times.minutes"))
            // Only while there is no answer. It is theirs to take, so it is never filled in.
            if timing.seconds == nil, typed[step.id].isNilOrBlank, let usual = book.usualTime(step, in: id) {
                let (from, to) = (String(usual.lowerBound), String(usual.upperBound))
                Text(from == to ? ProtocolText().counted("plan.usual.same", usual.lowerBound) : Copy.text("plan.usual", from, to))
                    .foregroundStyle(Look.faintInk)
                Button { typed[step.id] = to } label: {
                    Text(Copy.text("plan.usual.use", to)).frame(maxWidth: .infinity)
                }
                .buttonStyle(InkButtonStyle())
            }
        }
    }

    private static func minutes(_ seconds: Int) -> String { NumberEntry.text(Double(seconds) / 60) }

    private func isHandsOn(_ step: ProtocolStep) -> Binding<Bool> {
        Binding { book.plan.timing(step).isHandsOn } set: { new in
            book.change { $0.answers[step.id] = .init(step: step.name, seconds: $0.timing(step).seconds, isHandsOn: new) }
        }
    }

    /// Returns false if a number cannot be read. An empty one is left as not known.
    private func save(_ steps: [ProtocolStep]) -> Bool {
        problem = nil
        for step in steps {
            guard let words = typed[step.id] else { continue }
            var seconds: Int?
            if !words.isBlank {
                // Under a week, so a slip of the finger cannot run off the end of the timeline.
                guard let minutes = NumberEntry.read(words), minutes >= 0, minutes <= 7 * 24 * 60 else {
                    problem = step.id
                    AccessibilityNotification.Announcement(Copy.text("plan.times.bad")).post()
                    return false
                }
                seconds = Int((minutes * 60).rounded(.up))
            }
            book.change { $0.answers[step.id] = .init(step: step.name, seconds: seconds, isHandsOn: $0.timing(step).isHandsOn) }
        }
        return true
    }
}

/// Moves one protocol to a time of the person's choosing.
struct MoveSheet: View {
    let id: UUID
    @Environment(DayBook.self) private var book
    @Environment(\.dismiss) private var dismiss

    var body: some View {
        let day = book.day(at: .now)
        let row = day.rows.first { $0.id == id }
        PlanSheet(title: Copy.text("plan.move.title", row?.name ?? "")) {
            Text(Copy.text("plan.move.body")).foregroundStyle(Look.faintInk)
            DatePicker(
                Copy.text("plan.move.time"),
                selection: Binding { row?.notBefore ?? day.date(row?.placed.first?.start ?? 0) } set: { set($0) }, in: day.start...
            )
            .sketchCard()
            if row?.notBefore != nil {
                Button {
                    set(nil)
                    dismiss()
                } label: { Text(Copy.text("plan.row.any")).frame(maxWidth: .infinity) }
                    .buttonStyle(InkButtonStyle())
            }
        }
    }

    private func set(_ date: Date?) {
        book.change { plan in
            guard let index = plan.items.firstIndex(where: { $0.id == id }) else { return }
            plan.items[index].notBefore = date
        }
    }
}

private extension String? {
    var isNilOrBlank: Bool { self?.isBlank ?? true }
}
