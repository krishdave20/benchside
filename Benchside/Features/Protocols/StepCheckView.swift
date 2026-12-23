import SwiftUI

/// The steps as the app read them, wherever they came from. Nothing is saved until every unclear number is settled.
struct StepCheckView: View {
    @State var draft: ProtocolDraft
    @State var name: String
    /// Pages of a PDF that had nothing to read, so nothing goes missing without a word.
    var emptyPages: [Int] = []
    let saved: (UUID) -> Void
    @Environment(ItemKeeper<SavedProtocol>.self) private var library
    @State private var removed: RemovedStep<DraftStep>?
    @State private var problem: String?
    @FocusState private var isNaming: Bool
    private let text = ProtocolText()

    var body: some View {
        ScrollViewReader { page in
            ScrollView {
                VStack(alignment: .leading, spacing: 14) {
                    TextField(Copy.text("protocol.name"), text: $name, prompt: prompt)
                        .font(Look.title(.title3))
                        .submitLabel(.done)
                        .focused($isNaming)
                        .inkField(isFocused: isNaming)
                        .id("name")
                    Text(Copy.text("protocol.check.hint")).font(.subheadline).foregroundStyle(Look.faintInk)
                    if !emptyPages.isEmpty { ProblemLabel(text: text.emptyPages(emptyPages)) }
                    // At a glance, and each step's own timers are on its card.
                    Label(text.timedSteps(draft.steps.count { !$0.timers.isEmpty }, of: draft.steps.count), systemImage: "timer").font(.headline)
                    if draft.unclearSteps > 0 {
                        ProblemLabel(text: text.counted("protocol.check.unclear", draft.unclearSteps))
                    }
                    if draft.hasMovedReferences {
                        Label(Copy.text("protocol.check.moved"), systemImage: "arrow.left.arrow.right").font(.subheadline)
                    }
                    if let materials = draft.materials { MaterialsQuestion(list: materials, draft: $draft) }
                    ForEach(Array(draft.steps.enumerated()), id: \.element.id) { index, step in
                        CheckCard(step: binding(step), number: index + 1) {
                            removed = .take(step.id, from: &draft.steps)
                        }
                        .id(step.id)
                    }
                }
                .padding(20)
            }
            .scrollDismissesKeyboard(.interactively)
            .safeAreaInset(edge: .bottom) { saveBar(page) }
        }
        .background { PageBackground() }
        .foregroundStyle(Look.ink)
        .navigationTitle(Copy.text("protocol.check.title"))
        .navigationBarTitleDisplayMode(.inline)
        .onChange(of: name) { problem = nil }
        .onChange(of: draft) { problem = nil }
        .sensoryFeedback(.warning, trigger: problem) { _, new in new != nil }
    }

    private var prompt: Text { Text(Copy.text("protocol.name")).foregroundStyle(Look.faintInk) }

    private func saveBar(_ page: ScrollViewProxy) -> some View {
        VStack(spacing: 10) {
            StepUndoBar(removed: $removed, steps: $draft.steps)
            if let problem { ProblemLabel(text: problem) }
            Button { save(page) } label: { Text(Copy.text("protocol.save")).frame(maxWidth: .infinity) }
                .buttonStyle(InkButtonStyle(isProminent: true))
        }
        .padding(.horizontal, 20)
        .padding(.vertical, 12)
        .background(Look.page)
    }

    /// Found by ID each time. An index would point at the wrong step after one is removed.
    private func binding(_ step: DraftStep) -> Binding<DraftStep> {
        Binding {
            draft.steps.first { $0.id == step.id } ?? step
        } set: { new in
            if let index = draft.steps.firstIndex(where: { $0.id == new.id }) { draft.steps[index] = new }
        }
    }

    private func save(_ page: ScrollViewProxy) {
        if let step = draft.steps.first(where: \.isUnclear) {
            page.scrollTo(step.id, anchor: .top)
            show(text.counted("protocol.check.unclear", draft.unclearSteps))
        } else if name.isBlank {
            page.scrollTo("name", anchor: .top)
            isNaming = true
            show(Copy.text("protocol.check.name"))
        } else {
            do {
                saved(try library.add(draft.content(named: name)))
            } catch {
                show(Copy.text("protocol.problem.other"))
            }
        }
    }

    private func show(_ text: String) {
        problem = text
        AccessibilityNotification.Announcement(text).post()
    }
}

/// A list of what to get, which was kept out of the steps. One tap puts it in, and another takes it out.
private struct MaterialsQuestion: View {
    let list: MaterialsList
    @Binding var draft: ProtocolDraft

    var body: some View {
        VStack(alignment: .leading, spacing: 10) {
            Label(Copy.text(list.areNotes ? "protocol.check.materials" : "protocol.check.materials.steps"), systemImage: "list.bullet")
                .font(.headline)
            if list.areNotes { Text(list.text).font(.subheadline) }
            Button(Copy.text(list.areNotes ? "protocol.check.materials.toSteps" : "protocol.check.materials.toNotes")) {
                if list.areNotes { draft.makeMaterialsSteps() } else { draft.makeMaterialsNotes() }
            }
            .buttonStyle(InkButtonStyle())
        }
        .sketchCard()
    }
}

/// One line of the text, and what was read from it.
private struct CheckCard: View {
    @Binding var step: DraftStep
    let number: Int
    let remove: () -> Void
    private let text = ProtocolText()

    var body: some View {
        HStack(alignment: .firstTextBaseline, spacing: 12) {
            StepNumber(number: number)
            VStack(alignment: .leading, spacing: 10) {
                Text(step.name).font(.headline)
                    .accessibilityLabel("\(Copy.text("protocol.step.number", String(number))), \(step.name)")
                if let label = step.label, label != String(number) {
                    Text(Copy.text("protocol.check.label", label)).font(.footnote).foregroundStyle(Look.faintInk)
                }
                if !step.notes.isBlank { Text(step.notes).font(.subheadline).foregroundStyle(Look.faintInk) }
                DraftTimers(step: $step)
                ReadingView(reading: $step.temperature, question: "protocol.check.temperature", fact: text.fact)
                ReadingView(reading: $step.speed, question: "protocol.check.speed", fact: text.fact)
                ReadyMarks(step: step.step, marks: step.step.toGetReady) { step.ready = $0 }
            }
            Spacer(minLength: 0)
            Button(action: remove) {
                Image(systemName: "xmark").font(.headline).foregroundStyle(Look.faintInk)
                    .frame(width: 44, height: 44)
                    .contentShape(Rectangle())
            }
            .accessibilityLabel(Copy.text("protocol.check.remove"))
        }
        .sketchCard()
    }
}

/// A number that was read, with a way to leave it out, or the choices for one that is unclear.
struct ReadingView<Value: Hashable & Sendable>: View {
    @Binding var reading: Reading<Value>
    let question: String
    let fact: (Value) -> ProtocolText.Fact

    var body: some View {
        switch reading {
        case .none: EmptyView()
        case .read(let value):
            Menu {
                Button(Copy.text("protocol.check.none"), systemImage: "minus.circle") { reading = .none }
            } label: {
                HStack(spacing: 8) {
                    FactRow(facts: [fact(value)])
                    Image(systemName: "chevron.up.chevron.down").font(.caption.bold()).foregroundStyle(Look.accent)
                }
                .frame(minHeight: 44)
                .contentShape(Rectangle())
            }
            .accessibilityLabel(fact(value).spoken)
            .accessibilityHint(Copy.text("protocol.check.drop.hint"))
        case .unclear(let options):
            VStack(alignment: .leading, spacing: 8) {
                ProblemLabel(text: Copy.text(question))
                if options.isEmpty { Text(Copy.text("protocol.check.fix")).font(.subheadline) }
                ForEach(options, id: \.self) { option in
                    Button { reading = .read(option) } label: { FactRow(facts: [fact(option)]) }
                }
                Button(Copy.text("protocol.check.none")) { reading = .none }
            }
            .buttonStyle(InkButtonStyle())
        }
    }
}
