import SwiftUI

/// Balance the rotor. Five short rounds, no clock and no score. A timer that goes off ends it, because
/// the bench always comes first.
struct RotorGamePage: View {
    @State private var round = 0
    @State private var puzzle = Self.puzzle(0)
    /// How many timers were already waiting when the game opened.
    @State private var waitingBefore: Int?
    @State private var isStopped = false
    @Environment(TimerBoard.self) private var board
    @Environment(\.staysStill) private var staysStill

    var body: some View {
        SettingsScroll(title: "fun.game") {
            VStack(spacing: 20) {
                if isStopped {
                    Labware(kind: .timer, mood: .happy).frame(height: 130)
                    Text(Copy.text("fun.game.timer")).font(Look.title(.title2))
                } else if round >= RotorPuzzle.rounds {
                    Labware(kind: .centrifuge, mood: .happy).frame(height: 150)
                    Text(Copy.text("fun.game.done")).font(Look.title(.title2))
                    Button(Copy.text("fun.game.again")) { start(0) }.buttonStyle(InkButtonStyle(isProminent: true))
                } else {
                    play
                }
                Text(Copy.text("fun.game.note")).font(.subheadline).foregroundStyle(Look.faintInk)
            }
            .multilineTextAlignment(.center)
            .frame(maxWidth: .infinity)
        }
        .buzzes(.success, trigger: puzzle.isSolved) { _, isSolved in isSolved }
        .task { await watchTimers() }
    }

    @ViewBuilder private var play: some View {
        Text(Copy.text("fun.game.round", String(round + 1), String(RotorPuzzle.rounds))).monospacedDigit().foregroundStyle(Look.faintInk)
        Text(status).font(Look.title(.title3))
        RotorBoard(puzzle: puzzle) { hole in
            puzzle.tap(hole)
            (puzzle.isSolved ? LittleSounds.ding : .pop).play()
            if puzzle.isSolved { AccessibilityNotification.Announcement(status).post() }
        }
        .rotationEffect(.degrees(puzzle.isSolved && !staysStill ? 360 : 0))
        .animation(staysStill || !puzzle.isSolved ? nil : .easeInOut(duration: 0.9), value: puzzle.isSolved)
        // Always here, so that nothing jumps when the rotor balances.
        Button(Copy.text("fun.game.next")) { start(round + 1) }
            .buttonStyle(InkButtonStyle(isProminent: true))
            .disabled(!puzzle.isSolved)
            .opacity(puzzle.isSolved ? 1 : 0.35)
    }

    private var status: String {
        if puzzle.isSolved { return Copy.text("fun.game.balanced") }
        return puzzle.left == 0 ? Copy.text("fun.game.wobbly") : Copy.text("fun.game.left", String(puzzle.left))
    }

    private static func puzzle(_ round: Int) -> RotorPuzzle {
        var random = SystemRandomNumberGenerator()
        return RotorPuzzle(round: round, using: &random)
    }

    private func start(_ next: Int) {
        round = next
        if next < RotorPuzzle.rounds { puzzle = Self.puzzle(next) }
    }

    /// Looks once a second. It ends by itself when the page closes.
    private func watchTimers() async {
        while !Task.isCancelled, !isStopped {
            let waiting = board.timers.runs.count { [.finished, .holding].contains($0.phase(at: .now)) }
            if let before = waitingBefore, waiting > before { isStopped = true }
            waitingBefore = min(waiting, waitingBefore ?? waiting)
            try? await Task.sleep(for: .seconds(1))
        }
    }
}

/// Twelve holes in a ring. The tubes that were there already are blue and cannot be moved.
private struct RotorBoard: View {
    let puzzle: RotorPuzzle
    let tap: (Int) -> Void
    private static let size: CGFloat = 290

    var body: some View {
        ZStack {
            SketchCircle().fill(Look.card).overlay { SketchCircle().stroke(Look.ink, lineWidth: Look.line) }
            Circle().stroke(Look.ink, lineWidth: 2).frame(width: 60, height: 60).accessibilityHidden(true)
            ForEach(0..<RotorPuzzle.holes, id: \.self) { hole in
                let angle = Double(hole) / Double(RotorPuzzle.holes) * 2 * .pi - .pi / 2
                Button { tap(hole) } label: { face(hole) }
                    .buttonStyle(.plain)
                    // Not disabled, which would fade the tubes that matter most.
                    .allowsHitTesting(!puzzle.fixed.contains(hole))
                    .accessibilityRemoveTraits(puzzle.fixed.contains(hole) ? .isButton : [])
                    .accessibilityLabel(Copy.text("fun.game.hole", String(hole + 1)))
                    .accessibilityValue(value(hole))
                    .offset(x: cos(angle) * 113, y: sin(angle) * 113)
            }
        }
        .frame(width: Self.size, height: Self.size)
    }

    private func face(_ hole: Int) -> some View {
        let (isFixed, isPlaced) = (puzzle.fixed.contains(hole), puzzle.placed.contains(hole))
        return Circle()
            .fill(isFixed ? Look.liquid : isPlaced ? Look.highlighter : Look.page)
            .overlay { Circle().stroke(Look.ink, lineWidth: isFixed || isPlaced ? 3 : 1.5) }
            // A cap, so that a tube and a hole differ in more than color.
            .overlay { if isFixed || isPlaced { Circle().stroke(Look.ink, lineWidth: 2).padding(9) } }
            .frame(width: 44, height: 44)
            .contentShape(Circle())
    }

    private func value(_ hole: Int) -> String {
        Copy.text(puzzle.fixed.contains(hole) ? "fun.game.fixed" : puzzle.placed.contains(hole) ? "fun.game.yours" : "fun.game.open")
    }
}
