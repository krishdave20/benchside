import SwiftUI

/// Erlen on his bench, to poke, swirl, dress and refill. The choices are saved, and he looks the same
/// everywhere in the app.
///
/// It needs nothing from the page it is on, except a margin of `SettingsStyle.margin` at the sides:
/// the bench runs past it to the edges of the screen.
struct MeetErlen: View {
    @AppStorage(FlaskLiquid.key) private var liquid = FlaskLiquid.copperSulfate
    @AppStorage(FlaskName.key) private var name = ""
    @State private var said = Reply.hello
    /// Counts every reaction, so the same move can play twice in a row.
    @State private var reactions = 0

    var body: some View {
        VStack(spacing: 14) {
            SpeechBubble(words: words(said), others: Reply.all.map(words))
            ErlenScene(said: said, reactions: reactions, react: react)
            LiquidName(liquid: liquid)
        }
        .frame(maxWidth: .infinity)
        .buzzes(.impact(weight: .light), trigger: reactions)
    }

    /// Only the hello has his name in it. The other lines ignore it.
    private func words(_ reply: Reply) -> String { Copy.text(reply.key, FlaskName.shown(name)) }

    private func react(_ reply: Reply) {
        said = reply
        (FlaskLiquid.allCases.map(Reply.filled).contains(reply) ? LittleSounds.plink : .pop).play()
        reactions += 1
        // Said aloud without the capitals, which VoiceOver may spell out.
        AccessibilityNotification.Announcement(Calm.down(words(reply))).post()
    }
}

/// What he says in the bubble. It is always as high as his longest line, so nothing under it moves.
struct SpeechBubble: View {
    let words: String
    /// Everything else he may say here.
    var others: [String] = []

    var body: some View {
        ZStack {
            // By place, because two plain lines can be the same.
            ForEach(Array(others.enumerated()), id: \.offset) { Text($0.element).hidden() }
            Text(words)
        }
        .font(.system(.title3, design: .serif, weight: .medium))
        .multilineTextAlignment(.center)
        .padding(.horizontal, 18)
        .padding(.vertical, 12)
        .frame(maxWidth: 340)
        .background(Look.card, in: SketchBox())
        .overlay { SketchBox().stroke(Look.ink, lineWidth: Look.line) }
        .overlay(alignment: .bottom) { tail.offset(x: 34, y: 11) }
    }

    /// Its paper covers the edge of the box where the two meet.
    private var tail: some View {
        ZStack {
            Path { path in
                path.move(to: .zero)
                path.addLine(to: CGPoint(x: 12, y: 13))
                path.addLine(to: CGPoint(x: 24, y: 0))
            }
            .fill(Look.card)
            Path { path in
                path.move(to: CGPoint(x: 0, y: 1.5))
                path.addLine(to: CGPoint(x: 12, y: 13))
                path.addLine(to: CGPoint(x: 24, y: 1.5))
            }
            .stroke(Look.ink, style: StrokeStyle(lineWidth: Look.line, lineCap: .round, lineJoin: .round))
        }
        .frame(width: 24, height: 13)
        .accessibilityHidden(true)
    }
}

/// What is in the flask now, in words, so nobody has to tell the colors apart by eye.
private struct LiquidName: View {
    let liquid: FlaskLiquid

    var body: some View {
        ZStack(alignment: .top) {
            ForEach(FlaskLiquid.allCases) { words($0).hidden() }
            words(liquid)
        }
        .multilineTextAlignment(.center)
        .accessibilityElement(children: .combine)
    }

    private func words(_ liquid: FlaskLiquid) -> some View {
        VStack(spacing: 2) {
            Text(Copy.text("look.liquid.\(liquid.rawValue)")).font(Look.title(.headline))
            Text(Copy.text("look.liquid.\(liquid.rawValue).color")).font(.subheadline).foregroundStyle(Look.faintInk)
        }
    }
}
