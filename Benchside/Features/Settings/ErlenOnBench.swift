import SwiftUI

/// Erlen, standing on the bench as on the website. A tap makes the flask do something silly.
struct ErlenOnBench: View {
    @Binding var taps: Int
    var height: CGFloat = 130
    /// The face between tricks.
    var mood = Labware.Mood.calm
    @State private var pose = Pose()
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    var body: some View {
        let trick = Trick.after(taps: taps)
        VStack(spacing: 0) {
            Button(action: tap) {
                Labware(kind: .flask, mood: trick?.mood ?? mood, outfit: trick?.outfit)
                    .frame(height: height)
                    .lands()
                    .rotationEffect(.degrees(pose.turn))
                    .scaleEffect(x: 1, y: pose.stretch, anchor: .bottom)
                    .offset(y: pose.lift)
                    .padding(.horizontal, 24)
                    .contentShape(Rectangle())
            }
            .buttonStyle(.plain)
            .accessibilityLabel(Copy.text("about.flask"))
            Look.agar
                .frame(height: 12)
                .overlay(alignment: .top) { Look.ink.frame(height: Look.line) }
                .overlay(alignment: .bottom) { Look.ink.frame(height: Look.line) }
                .accessibilityHidden(true)
        }
        .sensoryFeedback(.impact, trigger: taps)
    }

    private func tap() {
        taps += 1
        // With Reduce Motion the face still changes, and nothing moves.
        guard !reduceMotion, let trick = Trick.after(taps: taps) else { return }
        withAnimation(.spring(duration: 0.25)) {
            pose = trick.pose
        } completion: {
            withAnimation(.bouncy(duration: 0.5, extraBounce: 0.2)) { pose = Pose() }
        }
    }
}

struct Pose: Equatable {
    var turn = 0.0
    var stretch = 1.0
    var lift = 0.0
}

/// What the flask does at one tap.
struct Trick: Equatable {
    let name: String
    let mood: Labware.Mood
    var outfit: FlaskOutfit?
    var pose = Pose()

    /// Shown on the About page only.
    var line: String { Copy.text("about.tap.\(name)") }

    static let all = [
        Trick(name: "bloop", mood: .happy, pose: Pose(stretch: 1.1, lift: -20)),
        Trick(name: "tickle", mood: .happy, pose: Pose(turn: 14)),
        Trick(name: "swirl", mood: .thinking, pose: Pose(turn: -18)),
        Trick(name: "dizzy", mood: .unsure, pose: Pose(turn: 24)),
        Trick(name: "goggles", mood: .calm, outfit: .goggles, pose: Pose(lift: -12)),
        Trick(name: "squash", mood: .talking, pose: Pose(stretch: 0.6)),
        Trick(name: "settle", mood: .asleep, pose: Pose(turn: -6)),
        Trick(name: "party", mood: .happy, outfit: .partyHat, pose: Pose(stretch: 1.1, lift: -20)),
    ]
    /// For people who keep going.
    static let surprise = Trick(name: "twenty", mood: .happy, outfit: .partyHat, pose: Pose(turn: 360))

    static func after(taps: Int) -> Trick? {
        guard taps > 0 else { return nil }
        return taps.isMultiple(of: 20) ? surprise : all[(taps - 1) % all.count]
    }
}
