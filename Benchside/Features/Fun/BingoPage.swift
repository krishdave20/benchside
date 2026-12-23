import SwiftUI

struct BingoPage: View {
    private var extras: Extras { .shared }

    var body: some View {
        let card = extras.bingo
        SettingsScroll(title: "fun.bingo") {
            Text(Copy.text(card.hasBingo ? "fun.bingo.won" : "fun.bingo.body")).font(Look.title(.title3))
            LazyVGrid(columns: Array(repeating: GridItem(.flexible(), spacing: 8), count: BingoCard.side), spacing: 8) {
                ForEach(Array(card.squares.enumerated()), id: \.offset) { place, square in
                    BingoSquare(
                        words: Copy.text("fun.bingo.\(square)"), isMarked: card.marked.contains(place),
                        isWinning: card.winning.contains(place)
                    ) {
                        extras.bingo.tap(place)
                        LittleSounds.pop.play()
                    }
                }
            }
            Button(Copy.text("fun.bingo.new")) { extras.newBingoCard() }
                .buttonStyle(InkButtonStyle(isProminent: card.hasBingo))
                .frame(maxWidth: .infinity)
        }
        .buzzes(.selection, trigger: card.marked)
        .buzzes(.success, trigger: card.hasBingo) { _, isWon in isWon }
        .onChange(of: card.hasBingo) { _, isWon in if isWon { LittleSounds.ding.play() } }
    }
}

private struct BingoSquare: View {
    let words: String
    let isMarked: Bool
    let isWinning: Bool
    let tap: () -> Void

    var body: some View {
        Button(action: tap) {
            Text(words)
                .font(.system(.footnote, design: .rounded, weight: .semibold))
                .multilineTextAlignment(.center)
                // A long word in large type gets smaller instead of being cut in two.
                .minimumScaleFactor(0.6)
                .padding(8)
                .frame(maxWidth: .infinity, minHeight: 104, maxHeight: .infinity)
                .background(isWinning ? Look.highlighter : Look.card, in: SketchBox(corner: 12))
                .overlay { if isMarked { SketchCircle().stroke(Look.accent, lineWidth: 4).padding(6).accessibilityHidden(true) } }
                .overlay { SketchBox(corner: 12).stroke(Look.ink, lineWidth: 2) }
                .contentShape(Rectangle())
        }
        .buttonStyle(PressStyle())
        .accessibilityAddTraits(isMarked ? .isSelected : [])
    }
}
