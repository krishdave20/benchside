import Lexicon
import SwiftUI

/// One calculator. The answer appears under the fields as soon as they are all filled in, and
/// goes away the moment one no longer reads as a number.
struct CalculatorView: View {
    let lexicon: LabLexicon
    @State private var form: CalculatorForm
    @State private var kept = NotebookMark()
    @State private var waitingLine = Int.random(in: 1...3)
    @FocusState private var focus: Field?
    @Environment(ItemKeeper<Stock>.self) private var shelf
    @Environment(ItemKeeper<Pipette>.self) private var rack
    @Environment(ItemKeeper<Tube>.self) private var tubes
    @Environment(SessionLog.self) private var log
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
        _form = State(initialValue: form ?? CalculatorForm(calculator, remembering: last))
    }

    var body: some View {
        let outcome = form.outcome(lexicon: lexicon)
        ScrollView {
            VStack(alignment: .leading, spacing: 20) {
                VStack(alignment: .leading, spacing: 16) {
                    ForEach(form.lines) { line in
                        FormLineView(line: line, form: $form, lexicon: lexicon, focus: $focus)
                        if line.field == form.calculator.stockField { BottleOffer(form: $form, lexicon: lexicon) }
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
        .animation(reduceMotion ? nil : .snappy, value: form.lines.count)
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
        .sensoryFeedback(.success, trigger: isDone(outcome)) { _, done in done }
        .recordsAnswer(form.logged(outcome), isTyping: focus != nil, kept: $kept)
        .onDisappear { if isDone(form.outcome(lexicon: lexicon)) { form.save(to: defaults) } }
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
        }
    }

    /// Whoever clears an answer to start the next one is finished with it.
    private func clear() {
        kept.finish(form.logged(form.outcome(lexicon: lexicon)), in: log)
        form.clear()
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
        form.lines.first { $0.field == field }?.label.map { Copy.text($0) } ?? text.name(field)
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

    private var nextField: Field? {
        let typed = form.lines.filter { if case .choice = $0.entry { false } else { true } }.map(\.field)
        guard let focus, let index = typed.firstIndex(of: focus), index + 1 < typed.count else { return nil }
        return typed[index + 1]
    }
}

/// A name, a number and a unit, or a name and a menu.
private struct FormLineView: View {
    let line: FormLine
    @Binding var form: CalculatorForm
    let lexicon: LabLexicon
    var focus: FocusState<Field?>.Binding

    var body: some View {
        VStack(alignment: .leading, spacing: 6) {
            Text(name).font(.headline).accessibilityHidden(true)
            if case .choice(let choice) = line.entry {
                menu(choice)
            } else {
                HStack(spacing: 10) {
                    entry
                    unit
                }
            }
        }
    }

    private var name: String {
        if case .choice(let choice) = line.entry { return Copy.text("calc.label.choice.\(choice.rawValue)") }
        return line.label.map { Copy.text($0) } ?? CalculationText().name(line.field)
    }

    private var entry: some View {
        let isWhole = if case .count = line.entry { true } else { false }
        return TextField("", text: typed, prompt: Text(placeholder).foregroundStyle(Look.faintInk))
            .font(Look.number(.title3))
            .monospacedDigit()
            .keyboardType(isWhole ? .numberPad : .decimalPad)
            .focused(focus, equals: line.field)
            .inkField(isFocused: focus.wrappedValue == line.field)
            .accessibilityLabel(name)
            .accessibilityHint(line.usual.map { $0.isEmpty ? Copy.text("calc.optional") : Copy.text("calc.usual.label", $0) } ?? "")
    }

    /// Never a bare number, which could pass for something that was typed.
    private var placeholder: String {
        guard let usual = line.usual else { return "" }
        return usual.isEmpty ? Copy.text("calc.optional") : Copy.text("calc.usual", usual)
    }

    private var typed: Binding<String> {
        Binding(get: { form.text(line.field) }, set: { form.setText($0, for: line.field) })
    }

    @ViewBuilder private var unit: some View {
        if let unit = form.unit(line), !isUnitless(unit) {
            if line.units.count == 1 {
                Text(symbol(unit)).font(Look.number(.headline)).frame(minWidth: 72, alignment: .leading)
            } else {
                Menu {
                    ForEach(line.units) { choice in
                        Button(symbol(choice)) { form.setUnit(choice, for: line) }
                    }
                } label: {
                    MenuLabel(text: symbol(unit))
                }
                .accessibilityLabel(Copy.text("calc.unit", name))
                .accessibilityValue(symbol(unit))
            }
        }
    }

    /// The field name already says OD600, A260 or "Split, 1 to".
    private func isUnitless(_ unit: UnitChoice) -> Bool {
        unit.kind == "OpticalDensity" || unit.kind == "Absorbance" || line.field == .splitRatio
    }

    private func symbol(_ unit: UnitChoice) -> String { unit.symbol.trimmingCharacters(in: ["-"]) }

    private func menu(_ choice: FormChoice) -> some View {
        Menu {
            ForEach(Calculator.options(choice, in: lexicon), id: \.self) { option in
                Button(title(option)) { form.pick(option) }
            }
        } label: {
            MenuLabel(text: form.entries.choice.map(title) ?? Copy.text("calc.choose"), fills: true)
        }
        .accessibilityLabel(name)
        .accessibilityValue(form.entries.choice.map(title) ?? "")
    }

    private func title(_ option: String) -> String {
        option == Calculator.otherReagent ? Copy.text("calc.other") : option
    }
}
