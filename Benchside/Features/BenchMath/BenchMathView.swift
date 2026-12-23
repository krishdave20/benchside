import SwiftUI

/// One line to type a sum with units in, and how it was read.
struct BenchMathView: View {
    @State private var line: String
    @State private var kept = NotebookMark()
    @State private var waiting = Int.random(in: 1...2)
    @FocusState private var isFocused: Bool
    @Environment(SessionLog.self) private var log

    init(line: String = "") { _line = State(initialValue: line) }

    /// Things that take two or three taps to find on the keyboard.
    private static let pieces = ["×", "÷", "+", "−", "%", "(", ")", "µL", "mL", "µg", "mg"]

    var body: some View {
        let outcome = Self.outcome(line)
        ScrollView {
            VStack(alignment: .leading, spacing: 20) {
                VStack(alignment: .leading, spacing: 14) {
                    TextField("", text: $line, prompt: Text(Copy.text("math.example")).foregroundStyle(Look.faintInk))
                        .font(Look.number(.title2))
                        .keyboardType(.numbersAndPunctuation)
                        .textInputAutocapitalization(.never)
                        // Autocorrect turns mM into mm.
                        .autocorrectionDisabled()
                        .submitLabel(.done)
                        .focused($isFocused)
                        .inkField(isFocused: isFocused)
                        .accessibilityLabel(Copy.text("math.line"))
                    KeyGrid(narrowest: 64) {
                        ForEach(Self.pieces, id: \.self) { piece in
                            Button { add(piece) } label: { Text(piece).frame(maxWidth: .infinity) }
                                .accessibilityLabel(Copy.text("math.add", Copy.lookup("math.piece.\(piece)") ?? piece))
                        }
                    }
                    .buttonStyle(InkButtonStyle())
                }
                .sketchCard()
                answer(outcome)
            }
            .padding(20)
        }
        .scrollDismissesKeyboard(.interactively)
        .background { PageBackground() }
        .foregroundStyle(Look.ink)
        .navigationTitle(Copy.text("math.title"))
        .navigationBarTitleDisplayMode(.inline)
        .toolbar {
            ToolbarItem(placement: .topBarTrailing) {
                if !line.isEmpty {
                    Button(Copy.text("calc.clear")) {
                        kept.finish(logged(outcome), in: log)
                        line = ""
                    }
                }
            }
        }
        .recordsAnswer(logged(outcome), isTyping: isFocused, kept: $kept)
        .onAppear { isFocused = true }
    }

    /// At the end, which is where the cursor is while a sum is being typed.
    private func add(_ piece: String) {
        let isTight = line.isEmpty || line.hasSuffix(" ") || line.hasSuffix("(") || ["%", ")"].contains(piece)
        line += (isTight ? "" : " ") + piece
        if !["(", ")"].contains(piece) { line += " " }
    }

    // MARK: The answer

    enum Outcome: Equatable {
        case waiting
        case refused(BenchMath.Problem)
        case done(CalculationRecord, hasShare: Bool)
    }

    static func outcome(_ line: String, locale: Locale = .autoupdatingCurrent) -> Outcome {
        guard !line.isBlank else { return .waiting }
        do {
            let answer = try BenchMath.solve(line, locale: locale)
            return .done(BenchMath.record(line, answer), hasShare: answer.hasShare)
        } catch BenchMath.Problem.incomplete {
            return .waiting
        } catch {
            return .refused(error as? BenchMath.Problem ?? .incomplete)
        }
    }

    private func logged(_ outcome: Outcome) -> LoggedCalculation? {
        if case .done(let record, _) = outcome { LoggedCalculation(record) } else { nil }
    }

    @ViewBuilder private func answer(_ outcome: Outcome) -> some View {
        switch outcome {
        case .waiting:
            HStack(spacing: 14) {
                Labware(kind: .flask, mood: .calm).frame(width: 64, height: 84)
                Text(Copy.text("math.waiting.\(waiting)")).font(Look.title(.headline))
            }
            .accessibilityElement(children: .combine)
        case .refused(let problem):
            Label(Self.words(problem), systemImage: "exclamationmark.triangle.fill")
                .font(.title3.weight(.semibold))
                .symbolRenderingMode(.multicolor)
                .sketchCard()
        case .done(let record, let hasShare):
            VStack(alignment: .leading, spacing: 14) {
                if let item = record.results.first {
                    Text(QuantityText().screen(item.value, field: item.field, precision: .result))
                        .font(Look.number(.largeTitle))
                        .monospacedDigit()
                        .contentTransition(.numericText())
                        .minimumScaleFactor(0.5)
                        .highlighted()
                        .accessibilityLabel(QuantityText().spoken(item.value, field: item.field, precision: .result))
                }
                VStack(alignment: .leading, spacing: 4) {
                    Text(Copy.text("math.read")).font(.subheadline.weight(.semibold)).foregroundStyle(Look.faintInk)
                    Text(record.formula).font(Look.number(.title3)).monospacedDigit()
                }
                .accessibilityElement(children: .combine)
                if hasShare { Text(Copy.text("math.share")).font(.callout) }
            }
            .sketchCard()
            KeepLine(answer: LoggedCalculation(record), kept: $kept)
        }
    }

    static func words(_ problem: BenchMath.Problem) -> String {
        switch problem {
        case .incomplete: Copy.text("math.problem.incomplete")
        case .badNumber(let text): Copy.text("math.problem.badNumber", text)
        case .unknownUnit(let text): Copy.text("math.problem.unknownUnit", text)
        case .unexpected(let text): Copy.text("math.problem.unexpected", text)
        case .differentKinds(let first, let second): Copy.text("math.problem.differentKinds", first, second)
        case .percentOfNothing: Copy.text("math.problem.percentOfNothing")
        case .noSuchUnit: Copy.text("math.problem.noSuchUnit")
        case .dividedByZero: Copy.text("math.problem.dividedByZero")
        case .belowZero: Copy.text("math.problem.belowZero")
        case .tooLarge: Copy.text("math.problem.tooLarge")
        }
    }
}
