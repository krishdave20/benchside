import Lexicon
import SwiftUI

/// One calculator. The answer appears under the fields as soon as they are all filled in, and
/// goes away the moment one no longer reads as a number.
struct CalculatorView: View {
    let lexicon: LabLexicon
    @State private var form: CalculatorForm
    @State private var kept = NotebookMark()
    /// What was counted last, since coming back from another tab must not count it again.
    @State private var learned: CalculatorForm.Entries?
    @State private var waitingLine = Int.random(in: 1...3)
    @FocusState private var focus: FormSpot?
    @Environment(ItemKeeper<Stock>.self) private var shelf
    @Environment(ItemKeeper<Pipette>.self) private var rack
    @Environment(ItemKeeper<Tube>.self) private var tubes
    @Environment(SessionLog.self) private var log
    @Environment(ProfileKeeper.self) private var profile
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    private let last: CalculatorForm.Entries?
    private let text = CalculationText()

    /// Where last time's numbers are kept.
    private let defaults: UserDefaults

    /// `form` is for one that is filled in already.
    init(calculator: Calculator, lexicon: LabLexicon, form: CalculatorForm? = nil, defaults: UserDefaults = .standard) {
        self.lexicon = lexicon
        self.defaults = defaults
        last = CalculatorForm.last(calculator, in: defaults)
        _form = State(initialValue: form ?? CalculatorForm(calculator, remembering: last, usual: .saved(in: defaults)))
    }

    var body: some View {
        let outcome = form.outcome(lexicon: lexicon)
        ScrollView {
            VStack(alignment: .leading, spacing: 20) {
                VStack(alignment: .leading, spacing: 16) {
                    ForEach(form.lines) { line in
                        FormLineView(line: line, form: $form, lexicon: lexicon, focus: $focus)
                        HabitOffer(line: line, form: $form)
                        if line.field == form.calculator.stockField { BottleOffer(form: $form, lexicon: lexicon) }
                    }
                    if form.hasRows { FormRowsView(form: $form, lexicon: lexicon, focus: $focus) }
                    if let note = Copy.lookup("calc.note.\(form.calculator.rawValue)") {
                        Text(note).font(.footnote).foregroundStyle(Look.faintInk)
                    }
                    if form.isEmpty, let last {
                        Button(Copy.text("calc.refill")) { form.refill(from: last, bottles: shelf.items) }.buttonStyle(InkButtonStyle())
                    }
                }
                .sketchCard()
                answer(outcome)
            }
            .padding(20)
        }
        .scrollDismissesKeyboard(.interactively)
        .background { PageBackground() }
        .foregroundStyle(Look.ink)
        .animation(reduceMotion ? nil : .snappy, value: form.lines.count + form.rows.count)
        .animation(reduceMotion ? nil : .bouncy, value: form.bottle)
        .navigationTitle(Copy.text("calc.name.\(form.calculator.rawValue)"))
        .navigationBarTitleDisplayMode(.inline)
        .toolbar {
            keyboardBar
            ToolbarItemGroup(placement: .topBarTrailing) {
                if !form.isEmpty { Button(Copy.text("calc.clear"), action: clear) }
                Menu { PinButton(.calculator(form.calculator)) } label: {
                    Label(Copy.text("pin.more.calculator"), systemImage: "ellipsis.circle")
                }
            }
        }
        // The number pad covers the answer, so while it is up the answer also sits above it.
        .safeAreaInset(edge: .bottom) {
            if focus != nil { CalculatorPeek(outcome: outcome, unreadable: unreadable(outcome), bottle: form.bottle, kit: kit) }
        }
        .buzzes(.success, trigger: isDone(outcome)) { _, done in done }
        .recordsAnswer(form.logged(outcome), isTyping: focus != nil, kept: $kept)
        .onDisappear {
            let outcome = form.outcome(lexicon: lexicon)
            if isDone(outcome) { form.save(to: defaults) }
            learn(from: outcome)
        }
    }

    private var kit: BenchKit { BenchKit(pipettes: rack.items, tubes: tubes.items) }

    // MARK: Answer

    @ViewBuilder private func answer(_ outcome: CalculatorForm.Outcome) -> some View {
        switch outcome {
        case .incomplete:
            HStack(spacing: 14) {
                Labware(kind: .flask, mood: .calm).frame(width: 64, height: 84)
                Text(Copy.text("calc.waiting.\(waitingLine)")).font(Look.title(.headline))
            }
            .accessibilityElement(children: .combine)
        case .unreadable(let field):
            problem(unreadableText(field))
        case .refused(let error):
            problem(text.error(error))
        case .done(let record):
            RecordView(record: record, reagent: form.reagent, kit: kit)
                .sketchCard()
                .transition(reduceMotion ? .opacity : .scale(scale: 0.96).combined(with: .opacity))
            if let answer = form.logged(outcome) { KeepLine(answer: answer, kept: $kept) }
            if let made = form.madeBottle(initials: profile.profile.initials) { SaveAsBottle(draft: made) }
        }
    }

    /// Whoever clears an answer to start the next one is finished with it.
    private func clear() {
        let outcome = form.outcome(lexicon: lexicon)
        kept.finish(form.logged(outcome), in: log)
        learn(from: outcome)
        learned = nil
        form.clear()
    }

    private func learn(from outcome: CalculatorForm.Outcome) {
        guard isDone(outcome), form.entries != learned else { return }
        form.learn(from: outcome, in: defaults)
        learned = form.entries
    }

    private func unreadableText(_ field: Field) -> String { Copy.text("calc.unreadable", name(field)) }

    private func unreadable(_ outcome: CalculatorForm.Outcome) -> String? {
        if case .unreadable(let field) = outcome { unreadableText(field) } else { nil }
    }

    private func problem(_ message: String) -> some View {
        Label(message, systemImage: "exclamationmark.triangle.fill")
            .font(.title3.weight(.semibold))
            .symbolRenderingMode(.multicolor)
            .sketchCard()
    }

    private func name(_ field: Field) -> String {
        (form.lines + form.calculator.rowLines).first { $0.field == field }?.label.map { Copy.text($0) } ?? text.name(field)
    }

    private func isDone(_ outcome: CalculatorForm.Outcome) -> Bool {
        if case .done = outcome { true } else { false }
    }

    // MARK: Keyboard

    /// The number pad has no return button, so Next and Done sit above it.
    @ToolbarContentBuilder private var keyboardBar: some ToolbarContent {
        ToolbarItemGroup(placement: .keyboard) {
            Spacer()
            if let next = nextField { Button(Copy.text("calc.next")) { focus = next } }
            Button(Copy.text("calc.done")) { focus = nil }.fontWeight(.bold)
        }
    }

    private var nextField: FormSpot? {
        let typed = form.spots
        guard let focus, let index = typed.firstIndex(of: focus), index + 1 < typed.count else { return nil }
        return typed[index + 1]
    }
}
