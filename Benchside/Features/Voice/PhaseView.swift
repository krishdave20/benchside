import SwiftUI

/// The top of the main screen: what was heard, and what came of it.
struct PhaseView: View {
    let flow: VoiceFlow
    let figure: Int
    @Environment(ItemKeeper<Pipette>.self) private var rack
    @Environment(ItemKeeper<Tube>.self) private var tubes
    @Environment(\.openURL) private var openURL
    /// Chosen once, so the line does not change while someone reads it.
    @State private var idleLine = Int.random(in: 1...3)
    /// Which answer was put in the Notebook from here.
    @State private var kept = NotebookMark()

    private let intents = IntentText()
    private var spoken: SpokenText { SpokenText(intents: intents) }

    var body: some View {
        VStack(alignment: .leading, spacing: 20) {
            if let problem = flow.problem { problemView(problem) }
            if case .listening(let heard) = flow.activity, showsHeard(heard) {
                message(heard.isEmpty ? Copy.text("listen.listening") : heard)
            } else {
                phaseView
            }
        }
        .foregroundStyle(Look.ink)
        .frame(maxWidth: .infinity, alignment: .leading)
    }

    /// A read-back has to stay in view while the app listens for a "no".
    private func showsHeard(_ heard: String) -> Bool {
        switch flow.conversation.phase {
        case .proposed, .asking, .suggested, .askingTime, .askingNote, .choosing, .thing: false
        // The answer stays while there is still time to add something.
        case .answered, .done, .refused, .notAvailable, .notice: !heard.isEmpty
        default: true
        }
    }

    @ViewBuilder private var phaseView: some View {
        switch flow.conversation.phase {
        case .idle:
            // With a problem on screen, a joke about the bench would be in the way.
            if flow.problem == nil { idle }
        case .proposed(let proposal):
            RecordView(record: proposal.record, reagent: proposal.request.reagent?.canonical, showsResult: false)
                .sketchCard()
            issueList(proposal.issues)
        case .asking(let question): asking(question)
        case .answered(let answer):
            RecordView(
                record: answer.record, reagent: answer.request.reagent?.canonical, figure: figure,
                kit: BenchKit(pipettes: rack.items, tubes: tubes.items))
                .sketchCard()
            // In a session it is there already.
            KeepLine(answer: LoggedCalculation(answer.record, reagent: answer.request.reagent?.canonical), kept: $kept)
        case .refused(let request, let error):
            // The reason comes first. The inputs below it carry the calculation's name.
            message(intents.calculations.error(error))
            known(request)
        case .suggested(let suggestion):
            message(intents.understood(suggestion.intent))
            issueList(suggestion.issues)
        case .askingTime(let name, _):
            message(spoken.line(for: flow.conversation) ?? "", detail: name.map { TimerText().name($0) })
            Button(Copy.text("confirm.cancel")) { flow.cancel() }.buttonStyle(InkButtonStyle())
        case .askingNote:
            message(spoken.line(for: flow.conversation) ?? "")
            Button(Copy.text("confirm.cancel")) { flow.cancel() }.buttonStyle(InkButtonStyle())
        case .choosing(let readings): ReadingsView(flow: flow, readings: readings)
        case .thing(.ask(let question)): ThingQuestionView(flow: flow, question: question)
        case .thing(.confirm(let proposal)): message(proposal.readBack)
        case .ready, .thing(.plan), .thing(.act): EmptyView()
        case .done(let reply): message(reply.text, detail: reply.isChat ? Copy.text("talk.caption") : nil)
        case .notAvailable(let intent):
            message(intents.understood(intent), detail: intents.notBuilt(intent))
        case .notice(let notice):
            if case .notUnderstood = notice {
                message(spoken.text(notice), detail: Copy.text("notice.notUnderstood.next"))
            } else {
                message(spoken.text(notice))
            }
        }
    }

    private var idle: some View {
        message(
            Copy.text("idle.title.\(idleLine)"),
            detail: Copy.text("idle.example", Copy.text("idle.example.\(idleLine)")))
    }

    @ViewBuilder private func asking(_ question: Conversation.Question) -> some View {
        if question.wasUnclear, question.kind != .sayAgain {
            Text(Copy.text("ask.unclear")).foregroundStyle(Look.faintInk)
        }
        Text(intents.ask(question))
            .font(Look.title())
            .accessibilityAddTraits(.isHeader)
        issueList(question.issues)
        known(question.request)
        Button(Copy.text("confirm.cancel")) { flow.cancel() }
            .buttonStyle(InkButtonStyle())
    }

    /// What the app already has, so nobody repeats it.
    @ViewBuilder private func known(_ request: CalculationRequest) -> some View {
        if !request.known.isEmpty {
            VStack(alignment: .leading, spacing: 8) {
                Text(intents.calculations.title(request.kind, reagent: request.reagent?.canonical))
                    .font(.subheadline.weight(.semibold))
                    .foregroundStyle(Look.faintInk)
                ForEach(request.known, id: \.self) { item in
                    LabeledContent(
                        intents.calculations.label(item),
                        value: intents.calculations.quantities.screen(item.value, field: item.field))
                        .monospacedDigit()
                        .accessibilityElement(children: .ignore)
                        .accessibilityLabel(intents.calculations.spoken(item, reagent: nil, precision: .input))
                }
            }
            .sketchCard()
        }
    }

    @ViewBuilder private func issueList(_ issues: [ParseIssue]) -> some View {
        ForEach(issues, id: \.self) { issue in
            Label(intents.issue(issue), systemImage: "questionmark.circle")
                .font(.callout)
        }
    }

    private func message(_ title: String, detail: String? = nil) -> some View {
        VStack(alignment: .leading, spacing: 8) {
            Text(title).font(Look.title())
            if let detail { Text(detail).font(.title3).foregroundStyle(Look.faintInk) }
        }
        .accessibilityElement(children: .combine)
    }

    private func problemView(_ problem: ListenProblem) -> some View {
        VStack(alignment: .leading, spacing: 12) {
            Label(Copy.text("problem.\(problem.rawValue)"), systemImage: "mic.slash.fill")
                .font(.title3.weight(.semibold))
            if problem.isFixedInSettings {
                Button(Copy.text("problem.settings")) {
                    if let url = URL(string: UIApplication.openSettingsURLString) { openURL(url) }
                }
                .buttonStyle(InkButtonStyle())
            }
        }
    }
}
