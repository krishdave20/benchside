import SwiftUI

/// The website's moves. Each plays once on the spot, ends where it began, and is skipped when
/// `staysStill` is set.
enum Move {
    case hop, squash, ring, spin

    /// One value and how long it takes to get there, in seconds.
    struct Beat {
        let value: Double
        let duration: Double
        init(_ value: Double, _ duration: Double) { (self.value, self.duration) = (value, duration) }
    }

    fileprivate var width: [Beat] {
        switch self {
        case .hop: [Beat(1.06, 0.125), Beat(0.97, 0.15), Beat(1.04, 0.135), Beat(1, 0.09)]
        case .squash: [Beat(1.1, 0.175), Beat(0.97, 0.175), Beat(1, 0.15)]
        case .ring, .spin: [Beat(1, 0.1)]
        }
    }

    fileprivate var height: [Beat] {
        switch self {
        case .hop: [Beat(0.93, 0.125), Beat(1.04, 0.15), Beat(0.96, 0.135), Beat(1, 0.09)]
        case .squash: [Beat(0.9, 0.175), Beat(1.03, 0.175), Beat(1, 0.15)]
        case .ring, .spin: [Beat(1, 0.1)]
        }
    }

    fileprivate var lift: [Beat] {
        switch self {
        case .hop: [Beat(0, 0.125), Beat(-12, 0.15), Beat(0, 0.135), Beat(0, 0.09)]
        case .squash, .ring, .spin: [Beat(0, 0.1)]
        }
    }

    /// Side to side on its foot, like a bell.
    fileprivate var tilt: [Beat] {
        switch self {
        case .ring: (0..<8).map { Beat($0.isMultiple(of: 2) ? -7 : 7, 0.1) } + [Beat(0, 0.08)]
        case .hop, .squash, .spin: [Beat(0, 0.1)]
        }
    }

    /// Head over heels.
    fileprivate var turn: [Beat] {
        switch self {
        case .spin: [Beat(360, 0.8)]
        case .hop, .squash, .ring: [Beat(0, 0.01)]
        }
    }
}

extension View {
    /// Plays a move each time the value changes.
    func moves(_ move: Move, on trigger: some Equatable) -> some View {
        modifier(Moves(move: move, trigger: trigger))
    }

    /// A small jump on the spot, each time the value changes.
    func hops(on trigger: some Equatable) -> some View { moves(.hop, on: trigger) }
}

private struct Pose {
    var width = 1.0
    var height = 1.0
    var lift = 0.0
    var tilt = 0.0
    var turn = 0.0
}

private extension View {
    /// Keyframes draw away from the main actor, so this may not belong to it.
    nonisolated func posed(_ pose: Pose) -> some View {
        rotationEffect(.degrees(pose.turn), anchor: UnitPoint(x: 0.5, y: 0.6))
            .rotationEffect(.degrees(pose.tilt), anchor: .bottom)
            .scaleEffect(x: pose.width, y: pose.height, anchor: .bottom)
            .offset(y: pose.lift)
    }
}

private struct Moves<Trigger: Equatable>: ViewModifier {
    let move: Move
    let trigger: Trigger
    @State private var plays = 0
    @Environment(\.staysStill) private var staysStill

    func body(content: Content) -> some View {
        content
            .modifier(Plays(move: move, count: plays))
            .onChange(of: trigger) { if !staysStill { plays += 1 } }
    }
}

private struct Plays: ViewModifier {
    let move: Move
    let count: Int

    func body(content: Content) -> some View {
        content.keyframeAnimator(initialValue: Pose(), trigger: count) { view, pose in
            view.posed(pose)
        } keyframes: { _ in
            KeyframeTrack(\.width) { for beat in move.width { CubicKeyframe(beat.value, duration: beat.duration) } }
            KeyframeTrack(\.height) { for beat in move.height { CubicKeyframe(beat.value, duration: beat.duration) } }
            KeyframeTrack(\.lift) { for beat in move.lift { CubicKeyframe(beat.value, duration: beat.duration) } }
            KeyframeTrack(\.tilt) { for beat in move.tilt { CubicKeyframe(beat.value, duration: beat.duration) } }
            KeyframeTrack(\.turn) {
                // A spin ends at 360, which looks like 0. Without this the next move would unwind it.
                MoveKeyframe(0)
                for beat in move.turn { CubicKeyframe(beat.value, duration: beat.duration) }
            }
        }
    }
}
