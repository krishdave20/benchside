import SwiftUI

/// Erlen on his bench, as on the website's page about him. Poke him, dress him, or change what is
/// in the flask. The choices are saved, and the flask looks the same everywhere in the app.
struct MeetErlen: View {
    @AppStorage(FlaskOutfit.key) private var outfit = FlaskOutfit.none
    @AppStorage(FlaskLiquid.key) private var liquid = FlaskLiquid.copperSulfate
    @State private var said = Reply.hello
    @State private var pokes = 0
    /// Counts every reaction, so the same move can play twice in a row.
    @State private var reactions = 0

    var body: some View {
        VStack(spacing: 24) {
            VStack(spacing: 22) {
                SpeechBubble(key: said.key)
                onTheBench
            }
            outfits
            liquids
        }
        .frame(maxWidth: .infinity)
        .sensoryFeedback(.impact, trigger: reactions)
    }

    private var onTheBench: some View {
        VStack(spacing: 0) {
            Button {
                react(Reply.poke(pokes))
                pokes += 1
            } label: {
                Labware(kind: .flask, mood: said.mood)
                    .frame(height: 210)
                    .moves(said.move, on: reactions)
                    .lands()
                    .padding(.horizontal, 24)
                    .contentShape(Rectangle())
            }
            .buttonStyle(.plain)
            .accessibilityLabel(Copy.text("meet.poke"))
            // The drawing has a little room under its foot. This puts the foot on the bench.
            .padding(.bottom, -9)
            .zIndex(1)
            Look.agar
                .frame(height: 24)
                .overlay(alignment: .top) { Look.ink.frame(height: Look.line) }
                .overlay(alignment: .bottom) { Look.ink.frame(height: Look.line) }
                // From one edge of the screen to the other, past the margins of the page.
                .padding(.horizontal, -SettingsStyle.margin)
                .accessibilityHidden(true)
        }
    }

    private var outfits: some View {
        Wrap {
            ForEach(FlaskOutfit.allCases) { choice in
                Button(Copy.text("look.outfit.\(choice.rawValue)")) {
                    outfit = choice
                    react(Reply.wearing(choice))
                }
                .buttonStyle(InkPillStyle(isChosen: choice == outfit))
                .accessibilityAddTraits(choice == outfit ? .isSelected : [])
            }
        }
        .accessibilityElement(children: .contain)
        .accessibilityLabel(Copy.text("look.outfit"))
    }

    private var liquids: some View {
        Wrap(spacing: 6) {
            ForEach(FlaskLiquid.allCases) { choice in
                Button {
                    liquid = choice
                    react(Reply.filled(with: choice))
                } label: {
                    LiquidSwatch(color: choice.color, isChosen: choice == liquid)
                }
                .buttonStyle(PressStyle())
                .accessibilityLabel(Copy.text(
                    "meet.liquid", Copy.text("look.liquid.\(choice.rawValue).color"), Copy.text("look.liquid.\(choice.rawValue)")))
                .accessibilityAddTraits(choice == liquid ? .isSelected : [])
            }
        }
        .accessibilityElement(children: .contain)
        .accessibilityLabel(Copy.text("look.liquid"))
    }

    private func react(_ reply: Reply) {
        said = reply
        reactions += 1
        // Said aloud without the capitals, which VoiceOver may spell out.
        AccessibilityNotification.Announcement(Calm.down(Copy.text(reply.key))).post()
    }
}

/// What he says in the bubble. It is always as high as his longest line, so nothing under it moves.
private struct SpeechBubble: View {
    let key: String

    var body: some View {
        ZStack {
            ForEach(Reply.all, id: \.key) { Text(Copy.text($0.key)).hidden() }
            Text(Copy.text(key))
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

/// A round drop of the liquid. The one in use has a second ring around it.
private struct LiquidSwatch: View {
    let color: Color
    let isChosen: Bool

    var body: some View {
        Circle()
            .fill(color)
            .overlay { Circle().strokeBorder(Look.ink, lineWidth: Look.line) }
            .frame(width: 46, height: 46)
            .padding(3)
            .overlay { if isChosen { Circle().stroke(Look.ink, lineWidth: 3).padding(-1.5) } }
            .padding(4)
            .contentShape(Rectangle())
    }
}

/// One of a few choices. The one in use is filled with ink.
struct InkPillStyle: ButtonStyle {
    let isChosen: Bool

    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .font(.system(.headline, design: .rounded, weight: .bold))
            .multilineTextAlignment(.center)
            .padding(.horizontal, 15)
            .padding(.vertical, 8)
            .frame(minHeight: 46)
            .foregroundStyle(isChosen ? Look.page : Look.ink)
            .background(isChosen ? Look.ink : Look.card, in: SketchBox(corner: 15))
            .overlay { SketchBox(corner: 15).stroke(Look.ink, lineWidth: Look.line) }
            .contentShape(Rectangle())
            .opacity(configuration.isPressed ? 0.75 : 1)
    }
}
