import Lexicon
import SwiftUI

extension EnvironmentValues {
    /// The lab words, for a calculator opened from deep inside. Nil in previews.
    @Entry var lexicon: LabLexicon?
}

/// Remembers what was found in a step, because reading it takes too long to do on every redraw.
@MainActor enum StepHelps {
    private static var kept: [ProtocolStep: StepHelp] = [:]

    static func of(_ step: ProtocolStep) -> StepHelp {
        if let help = kept[step] { return help }
        // Enough for the longest protocol, and it can never grow without end.
        if kept.count > 400 { kept = [:] }
        let help = StepHelp(step)
        kept[step] = help
        return help
    }
}

/// The times and calculations in a step's words, one tap each.
struct StepHelpRow: View {
    let step: ProtocolStep
    let offers: [TimerProgram]
    var isQuiet = false
    /// True on the step that is being followed, where the voice can open a calculator too.
    var followsVoice = false
    let start: (TimerProgram) -> Void
    var keep: @MainActor @Sendable (LoggedCalculation) -> Void = { _ in }
    @State private var sheet: Sheet?
    @Environment(\.lexicon) private var lexicon
    @Environment(StepGuide.self) private var guide: StepGuide?

    private enum Sheet: Identifiable {
        case time
        case calculation(StepCalculation)
        var id: String { if case .calculation(let made) = self { made.tool.rawValue } else { "time" } }
    }

    var body: some View {
        let help = StepHelps.of(step)
        if !offers.isEmpty || help.hasOpenTime || !help.calculations.isEmpty {
            Wrap(spacing: isQuiet ? 18 : 10, lineSpacing: isQuiet ? 0 : 10, isCentered: false) {
                ForEach(offers, id: \.self) { program in
                    let fact = ProtocolText().timer(program)
                    button(fact.screen, "play.fill") { start(program) }
                        .accessibilityLabel(Copy.text("protocol.help.start", fact.spoken))
                }
                if help.hasOpenTime { button(Copy.text("protocol.help.time"), "timer") { sheet = .time } }
                if lexicon != nil {
                    ForEach(help.calculations, id: \.tool) { made in
                        button(made.title, "function") { sheet = .calculation(made) }
                    }
                }
            }
            .sheet(item: $sheet) { sheet in
                switch sheet {
                case .time:
                    WaitSheet(form: WaitForm(), title: "protocol.help.time") { wait in
                        if let program = TimerProgram.waits([wait]) { start(program) }
                    }
                case .calculation(let made): if let lexicon { StepCalculatorSheet(calculation: made, lexicon: lexicon, keep: keep) }
                }
            }
            .onChange(of: guide?.calculating) { _, made in
                guard followsVoice, let made else { return }
                sheet = .calculation(made)
                guide?.calculating = nil
            }
        }
    }

    @ViewBuilder private func button(_ title: String, _ symbol: String, _ action: @escaping () -> Void) -> some View {
        if isQuiet {
            Button(action: action) {
                Label(title, systemImage: symbol).labelStyle(FactLabelStyle())
                    .font(.system(.subheadline, design: .rounded, weight: .semibold))
                    .foregroundStyle(Look.accent)
                    .frame(minWidth: 44, minHeight: 44, alignment: .leading)
                    .contentShape(Rectangle())
            }
            .buttonStyle(.plain)
        } else {
            Button(action: action) { Label(title, systemImage: symbol) }.buttonStyle(InkButtonStyle())
        }
    }
}

/// A calculator over the step it is for. The answer is there when the step is back.
private struct StepCalculatorSheet: View {
    let calculation: StepCalculation
    let lexicon: LabLexicon
    let keep: @MainActor @Sendable (LoggedCalculation) -> Void
    @Environment(\.dismiss) private var dismiss

    var body: some View {
        NavigationStack {
            Group {
                if let calculator = calculation.calculator {
                    CalculatorView(calculator: calculator, lexicon: lexicon, form: calculation.form())
                } else {
                    MasterMixView()
                }
            }
            .toolbar { ToolbarItem(placement: .cancellationAction) { Button(Copy.text("protocol.done")) { dismiss() } } }
        }
        .tint(Look.accent)
        .environment(\.workedOut, keep)
    }
}
