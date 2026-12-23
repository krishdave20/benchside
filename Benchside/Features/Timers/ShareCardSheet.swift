import SwiftUI

/// The name of a timer, with a way to send a card while there is a time to put on one.
struct TimerTitle: View {
    let run: TimerRun
    let date: Date
    @State private var isMakingCard = false
    private let text = TimerText()

    var body: some View {
        HStack(alignment: .firstTextBaseline, spacing: 12) {
            Text(text.name(run.name)).font(Look.title(.title3))
            Spacer(minLength: 0)
            if ShareCard(run, at: date) != nil {
                Button { isMakingCard = true } label: {
                    Image(systemName: "square.and.arrow.up").font(.title3.weight(.semibold))
                        .foregroundStyle(Look.accent)
                        .frame(width: 44, height: 44)
                        .contentShape(Rectangle())
                }
                .buttonStyle(.plain)
                .accessibilityLabel(Copy.text("card.open", text.name(run.name)))
            }
        }
        .sheet(isPresented: $isMakingCard) { ShareCardSheet(run: run) }
    }
}

/// The card as it will be sent, with room for a line. It can also be held up to show someone.
/// Nothing goes anywhere until the person picks where.
struct ShareCardSheet: View {
    let run: TimerRun
    @State private var line = ""
    @State private var from = ""
    @FocusState private var focus: Entry?
    @Environment(ProfileKeeper.self) private var keeper
    @Environment(\.dismiss) private var dismiss

    private enum Entry { case line, from }

    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(alignment: .leading, spacing: 20) {
                    if let card = ShareCard(run, at: .now, line: line, from: from) {
                        ShareCardFace(card: card).clipShape(SketchBox(corner: 12))
                        entry("card.line", $line, .line, lines: 1...4)
                        VStack(alignment: .leading, spacing: 10) {
                            entry("card.from", $from, .from, lines: 1...1)
                            if from.isBlank, let name = keeper.profile.callName {
                                Button(Copy.text("card.from.mine", name)) { from = name }.buttonStyle(InkButtonStyle())
                            }
                        }
                        ShareLink(item: ShareCardPicture(card: card), preview: SharePreview(card.title)) {
                            Label(Copy.text("card.send"), systemImage: "square.and.arrow.up").frame(maxWidth: .infinity)
                        }
                        .buttonStyle(InkButtonStyle(isProminent: true))
                    } else {
                        Text(Copy.text("card.noTime")).font(.title3).sketchCard()
                    }
                }
                .padding(20)
            }
            .scrollDismissesKeyboard(.interactively)
            .background { PageBackground() }
            .foregroundStyle(Look.ink)
            .navigationTitle(Copy.text("card.title"))
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) { Button(Copy.text("note.close")) { dismiss() } }
            }
        }
        .tint(Look.accent)
    }

    private func entry(_ name: String, _ text: Binding<String>, _ entry: Entry, lines: ClosedRange<Int>) -> some View {
        VStack(alignment: .leading, spacing: 6) {
            Text(Copy.text(name)).font(.headline).accessibilityHidden(true)
            TextField("", text: text, prompt: Text(Copy.text("\(name).prompt")).foregroundStyle(Look.faintInk), axis: .vertical)
                .lineLimit(lines)
                .focused($focus, equals: entry)
                .padding(.vertical, 12)
                .inkField(isFocused: focus == entry)
                .accessibilityLabel(Copy.text(name))
        }
    }
}
