import SwiftUI

// Small movements shared by every screen, with the same timing as on the website. Each one plays
// once and stops, never waits for a tap or blocks one, and does nothing with Reduce Motion.
// Keep them on drawings and headings. Nothing moves behind a number.

extension View {
    /// A small jump on the spot, each time the value changes.
    func hops(on trigger: some Equatable) -> some View { modifier(Hop(trigger: trigger)) }

    /// Drops in from above and settles, once, when it first appears. Give each piece of a row a
    /// slightly later start.
    func lands(after delay: Double = 0) -> some View { modifier(Land(delay: delay)) }

    /// A highlighter stroke that goes over the words once, from left to right.
    func highlightedOnce() -> some View { modifier(Swipe()) }
}

/// A line that draws itself, for under a heading.
struct DrawnLine: View {
    @State private var end = 0.0
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    var body: some View {
        Wobble()
            .trim(from: 0, to: reduceMotion ? 1 : end)
            .stroke(Look.ink, style: StrokeStyle(lineWidth: Look.line, lineCap: .round))
            .frame(height: 6)
            .accessibilityHidden(true)
            .onAppear { withAnimation(.easeInOut(duration: 0.5)) { end = 1 } }
    }

    private struct Wobble: Shape {
        func path(in rect: CGRect) -> Path {
            Path { path in
                path.move(to: CGPoint(x: rect.minX, y: rect.midY + 1))
                path.addCurve(
                    to: CGPoint(x: rect.maxX, y: rect.midY),
                    control1: CGPoint(x: rect.width * 0.3, y: rect.minY),
                    control2: CGPoint(x: rect.width * 0.65, y: rect.maxY))
            }
        }
    }
}

/// How far something is squashed, stretched and lifted.
private struct Squash {
    var width = 1.0
    var height = 1.0
    var lift = 0.0
}

private extension View {
    nonisolated func squashed(_ squash: Squash) -> some View {
        scaleEffect(x: squash.width, y: squash.height, anchor: .bottom).offset(y: squash.lift)
    }
}

private struct Hop<Trigger: Equatable>: ViewModifier {
    let trigger: Trigger
    @State private var hops = 0
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    func body(content: Content) -> some View {
        content
            .keyframeAnimator(initialValue: Squash(), trigger: hops) { view, squash in
                view.squashed(squash)
            } keyframes: { _ in
                KeyframeTrack(\.width) {
                    CubicKeyframe(1.06, duration: 0.125)
                    CubicKeyframe(0.97, duration: 0.15)
                    CubicKeyframe(1.04, duration: 0.135)
                    CubicKeyframe(1, duration: 0.09)
                }
                KeyframeTrack(\.height) {
                    CubicKeyframe(0.93, duration: 0.125)
                    CubicKeyframe(1.04, duration: 0.15)
                    CubicKeyframe(0.96, duration: 0.135)
                    CubicKeyframe(1, duration: 0.09)
                }
                KeyframeTrack(\.lift) {
                    CubicKeyframe(0, duration: 0.125)
                    CubicKeyframe(-12, duration: 0.15)
                    CubicKeyframe(0, duration: 0.135)
                    CubicKeyframe(0, duration: 0.09)
                }
            }
            .onChange(of: trigger) { if !reduceMotion { hops += 1 } }
    }
}

private struct Land: ViewModifier {
    let delay: Double
    @State private var hasStarted = false
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    func body(content: Content) -> some View {
        content
            .keyframeAnimator(initialValue: Squash(), trigger: hasStarted) { view, squash in
                view.squashed(squash)
            } keyframes: { _ in
                KeyframeTrack(\.width) {
                    LinearKeyframe(1, duration: 0.4)
                    CubicKeyframe(1.12, duration: 0.05)
                    CubicKeyframe(0.97, duration: 0.13)
                    CubicKeyframe(1.04, duration: 0.1)
                    CubicKeyframe(1, duration: 0.07)
                }
                KeyframeTrack(\.height) {
                    LinearKeyframe(1, duration: 0.4)
                    CubicKeyframe(0.84, duration: 0.05)
                    CubicKeyframe(1.04, duration: 0.13)
                    CubicKeyframe(0.96, duration: 0.1)
                    CubicKeyframe(1, duration: 0.07)
                }
                KeyframeTrack(\.lift) {
                    MoveKeyframe(-320)
                    LinearKeyframe(0, duration: 0.42, timingCurve: .easeIn)
                    CubicKeyframe(-14, duration: 0.16)
                    CubicKeyframe(0, duration: 0.17)
                }
            }
            // Out of sight until the drop begins, so it is not seen standing there first.
            .opacity(hasStarted || reduceMotion ? 1 : 0)
            .task {
                guard !hasStarted, !reduceMotion else { return }
                try? await Task.sleep(for: .seconds(delay))
                hasStarted = true
            }
    }
}

private struct Swipe: ViewModifier {
    @State private var width = 0.0
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    func body(content: Content) -> some View {
        content
            .background {
                Color.clear.highlighted()
                    .mask(alignment: .leading) {
                        // Wider than the words, because the stroke starts and ends outside them.
                        GeometryReader { box in
                            Rectangle().frame(width: (box.size.width + 20) * (reduceMotion ? 1 : width)).offset(x: -10)
                        }
                    }
            }
            .onAppear { withAnimation(.easeInOut(duration: 0.45).delay(0.2)) { width = 1 } }
    }
}
