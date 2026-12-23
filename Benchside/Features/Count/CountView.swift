import SwiftUI

/// Tap anywhere on the big sheet to count one. A light tick for each, and a longer buzz every ten, so
/// the eyes can stay on the plate.
struct CountView: View {
    @AppStorage(Tally.savedKey) private var saved: Data?
    @State private var tally = Tally(saved: UserDefaults.standard.data(forKey: Tally.savedKey))
    @State private var offer: UndoOffer?
    @State private var line = Int.random(in: 1...2)
    @FocusState private var isNaming: Bool
    @ScaledMetric(relativeTo: .largeTitle) private var large = 110

    var body: some View {
        VStack(spacing: 14) {
            TextField("", text: $tally.name, prompt: Text(Copy.text("count.name")).foregroundStyle(Look.faintInk))
                .font(.title3)
                .focused($isNaming)
                .submitLabel(.done)
                .inkField(isFocused: isNaming)
                .accessibilityLabel(Copy.text("count.name"))
            if tally.isFinished { finished } else { target }
            buttons
        }
        .padding(16)
        .dynamicTypeSize(...DynamicTypeSize.accessibility1)
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .background { PageBackground() }
        .foregroundStyle(Look.ink)
        .navigationTitle(Copy.text("count.title"))
        .navigationBarTitleDisplayMode(.inline)
        .toolbar {
            ToolbarItem(placement: .topBarTrailing) {
                if tally.count > 0 { Button(Copy.text("count.again"), action: startAgain) }
            }
        }
        .onChange(of: tally) { saved = tally.saved }
        .sensoryFeedback(trigger: tally.count) { old, new in
            Tally.isTen(from: old, to: new) ? .success : .impact(weight: .light)
        }
        .recordsAnswer(answer, isTyping: isNaming, kept: $tally.kept)
        .offersUndo($offer)
    }

    private var answer: LoggedCalculation? { tally.record.map { LoggedCalculation($0) } }

    private var target: some View {
        Button {
            isNaming = false
            tally.add()
        } label: {
            VStack(spacing: 8) {
                number
                Text(Copy.text(tally.count == 0 ? "count.waiting.\(line)" : "count.tap")).font(Look.title(.title3)).multilineTextAlignment(.center)
            }
            .padding(20)
            .frame(maxWidth: .infinity, maxHeight: .infinity)
            .background(Look.card, in: SketchBox())
            .overlay { SketchBox().stroke(Look.ink, lineWidth: Look.line) }
            .contentShape(Rectangle())
        }
        // No press animation, because fast taps would make the whole page tremble.
        .buttonStyle(.plain)
        .accessibilityLabel(Copy.text("count.tap"))
        .accessibilityValue(String(tally.count))
    }

    private var finished: some View {
        VStack(spacing: 10) {
            number.highlighted()
            if let answer { KeepLine(answer: answer, kept: $tally.kept) }
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity)
    }

    private var number: some View {
        Text(String(tally.count))
            .font(.system(size: large, weight: .heavy, design: .rounded))
            .monospacedDigit()
            .lineLimit(1)
            .minimumScaleFactor(0.4)
    }

    @ViewBuilder private var buttons: some View {
        HStack(spacing: 10) {
            if tally.isFinished {
                Button { tally.goOn() } label: { Text(Copy.text("count.goOn")).frame(maxWidth: .infinity, minHeight: 52) }
            } else {
                Button { tally.undo() } label: {
                    Label(Copy.text("count.undo"), systemImage: "arrow.uturn.backward").frame(maxWidth: .infinity, minHeight: 52)
                }
                Button { tally.finish() } label: { Text(Copy.text("count.finish")).frame(maxWidth: .infinity, minHeight: 52) }
            }
        }
        .buttonStyle(InkButtonStyle())
        .disabled(tally.count == 0)
        .opacity(tally.count == 0 ? 0.5 : 1)
    }

    private func startAgain() {
        let before = tally
        let current = $tally
        tally = Tally()
        offer = UndoOffer(words: Copy.text("count.cleared", String(before.count))) { current.wrappedValue = before }
    }
}
