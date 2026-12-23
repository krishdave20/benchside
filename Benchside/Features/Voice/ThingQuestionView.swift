import SwiftUI

/// "Which one?" with a button for each, or a question that is answered by voice or by typing.
struct ThingQuestionView: View {
    let flow: VoiceFlow
    let question: ThingStep.Question

    var body: some View {
        if question.wasUnclear { Text(Copy.text("ask.unclear")).foregroundStyle(Look.faintInk) }
        Text(question.text)
            .font(Look.title())
            .accessibilityAddTraits(.isHeader)
        ForEach(Array(question.choices.enumerated()), id: \.element.id) { index, choice in
            Button { flow.pick(choice) } label: {
                // Numbered, because "the second one" is quicker to say than the whole label.
                Text("\(index + 1). \(choice.label)")
                    .multilineTextAlignment(.leading)
                    .frame(maxWidth: .infinity, minHeight: 44, alignment: .leading)
            }
            .buttonStyle(InkButtonStyle())
            .accessibilityLabel(choice.spoken ?? choice.label)
        }
        Button(Copy.text("confirm.cancel")) { flow.cancel() }.buttonStyle(InkButtonStyle())
    }
}
