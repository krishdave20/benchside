import SwiftUI

/// A circle drawn by hand: not quite round, like the corners of a `SketchBox`.
struct SketchCircle: Shape {
    func path(in rect: CGRect) -> Path {
        let (w, h) = (rect.width, rect.height)
        func point(_ x: CGFloat, _ y: CGFloat) -> CGPoint { CGPoint(x: rect.minX + x * w, y: rect.minY + y * h) }
        return Path { path in
            path.move(to: point(0.51, 0.005))
            path.addCurve(to: point(0.995, 0.48), control1: point(0.8, -0.005), control2: point(0.99, 0.2))
            path.addCurve(to: point(0.49, 0.99), control1: point(1.005, 0.79), control2: point(0.77, 1.0))
            path.addCurve(to: point(0.008, 0.51), control1: point(0.2, 0.985), control2: point(0.015, 0.8))
            path.addCurve(to: point(0.51, 0.005), control1: point(-0.005, 0.21), control2: point(0.21, 0.012))
            path.closeSubpath()
        }
    }
}

/// The microphone, inked and filled like the other main buttons.
struct MicFace: View {
    let symbol: String
    let title: String
    let isListening: Bool
    let size: CGFloat
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    var body: some View {
        VStack(spacing: 18) {
            Image(systemName: symbol)
                .font(.system(size: size * 0.4, weight: .bold))
                .symbolEffect(.variableColor.iterative, isActive: isListening && !reduceMotion)
                .foregroundStyle(Look.onAccent)
                .frame(width: size, height: size)
                .background(Look.signal, in: SketchCircle())
                .overlay { SketchCircle().stroke(Look.ink, lineWidth: Look.line) }
                .background { if isListening { rings } }
            BarCaption(words: title)
        }
        .frame(maxWidth: .infinity)
        .contentShape(Rectangle())
    }

    /// Pen strokes around the button while Erlen listens, like a ringing bell in a comic.
    private var rings: some View {
        ZStack {
            SketchCircle().stroke(Look.signal, lineWidth: Look.line).padding(-6)
            SketchCircle().stroke(Look.signal.opacity(0.5), lineWidth: Look.line).rotationEffect(.degrees(70)).padding(-12)
        }
        .phaseAnimator([false, true]) { rings, isWide in
            rings.scaleEffect(isWide && !reduceMotion ? 1.05 : 1)
        } animation: { _ in .easeInOut(duration: 0.7) }
    }
}

/// A smaller button beside the microphone. It fills with color while it is on.
struct BarFace: View {
    let symbol: String
    let title: String
    let isOn: Bool
    /// The height of the microphone, so both center on one line.
    let row: CGFloat

    var body: some View {
        VStack(spacing: 18) {
            Image(systemName: symbol)
                .font(.title2.weight(.semibold))
                .foregroundStyle(isOn ? Look.onAccent : Look.ink)
                .frame(width: 66, height: 58)
                .background(isOn ? Look.signal : Look.card, in: SketchBox(corner: 16))
                .overlay { SketchBox(corner: 16).stroke(Look.ink, lineWidth: Look.line) }
                .frame(height: row)
            BarCaption(words: title)
        }
        .frame(maxWidth: .infinity)
        .contentShape(Rectangle())
    }
}

private struct BarCaption: View {
    let words: String
    var body: some View {
        Text(words).font(.system(.subheadline, design: .rounded, weight: .bold)).multilineTextAlignment(.center)
    }
}

/// Sinks a little under the finger.
struct PressStyle: ButtonStyle {
    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .scaleEffect(configuration.isPressed ? 0.95 : 1)
            .opacity(configuration.isPressed ? 0.8 : 1)
            .animation(.snappy(duration: 0.15), value: configuration.isPressed)
    }
}
