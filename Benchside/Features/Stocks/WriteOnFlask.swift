import SwiftUI

/// A flask as wide as the page, with a strip of lab tape on it to write on.
struct WriteOnFlask<Words: View>: View {
    /// How much of the label is filled in, from 0 to 1. The liquid rises with it.
    let filled: Double
    let isHappy: Bool
    @ViewBuilder let words: Words
    @State private var isStuck = false
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    var body: some View {
        words
            .padding(.horizontal, 20)
            .padding(.vertical, 18)
            .frame(maxWidth: .infinity, alignment: .leading)
            .background(Tape.paper, in: TapeStrip())
            .overlay { TapeStrip().stroke(Look.ink, lineWidth: Look.line) }
            .foregroundStyle(Tape.ink)
            .rotationEffect(.degrees(isStuck || reduceMotion ? -1 : 5))
            .scaleEffect(isStuck || reduceMotion ? 1 : 1.06)
            .padding(.top, FlaskOutline.bodyTop + 30)
            .padding(.bottom, 34)
            // Wider than the glass, the way tape goes around a flask.
            .padding(.horizontal, 2)
            .background { glass.padding(.horizontal, 8) }
            .onAppear { withAnimation(.spring(duration: 0.45, bounce: 0.4).delay(0.15)) { isStuck = true } }
    }

    private var glass: some View {
        ZStack(alignment: .top) {
            FlaskOutline().fill(Look.card)
            Liquid(level: 0.42 + 0.3 * filled)
                .fill(Look.liquid)
                .clipShape(FlaskOutline())
                .animation(reduceMotion ? nil : .spring(duration: 0.7, bounce: 0.35), value: filled)
            FlaskOutline().stroke(Look.ink, style: StrokeStyle(lineWidth: 3.5, lineJoin: .round))
            SketchBox(corner: 9)
                .fill(Look.card)
                .overlay { SketchBox(corner: 9).stroke(Look.ink, lineWidth: 3.5) }
                .frame(width: 104, height: 24)
            FlaskFace(isHappy: isHappy).frame(width: 92, height: 44).padding(.top, FlaskOutline.bodyTop - 34)
        }
        .accessibilityHidden(true)
    }
}

/// The look of the tape. It is the same pale yellow in a light and a dark lab.
enum Tape {
    static let paper = Look.pair(0xFFF2BF, 0xFFF2BF)
    static let ink = Look.pair(0x1C2742, 0x1C2742)
    static let print = Look.pair(0x6B5E33, 0x6B5E33)
    static let pen = Look.pair(0xBF3D17, 0xBF3D17)

    /// Marker, as on every bottle in every lab. It grows with the text size chosen on the phone.
    static func marker(_ size: CGFloat, _ style: Font.TextStyle = .body) -> Font {
        .custom("MarkerFelt-Thin", size: size, relativeTo: style)
    }
}

/// One line on the tape: a small printed word, what is written, and the rule under it. While
/// someone writes on it, the marker rests at the end and moves with each letter.
struct TapeLine<Words: View>: View {
    let title: String
    var isWriting = false
    /// Changes with every letter.
    var letters = 0
    @ViewBuilder let words: Words
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            Text(title)
                .font(.system(.caption, design: .serif).weight(.semibold))
                .foregroundStyle(Tape.print)
                .accessibilityHidden(true)
            HStack(spacing: 6) {
                words.frame(maxWidth: .infinity, minHeight: 44, alignment: .leading)
                if isWriting {
                    MarkerPen()
                        .frame(width: 30, height: 40)
                        .rotationEffect(.degrees(reduceMotion ? 0 : letters.isMultiple(of: 2) ? -7 : 7), anchor: .bottomLeading)
                        .animation(.snappy(duration: 0.12), value: letters)
                        .transition(.opacity)
                }
            }
            RuledLine()
                .stroke(isWriting ? Tape.pen : Tape.ink.opacity(0.45), style: StrokeStyle(lineWidth: isWriting ? 3 : 1.5, lineCap: .round))
                .frame(height: 4)
        }
        .animation(reduceMotion ? nil : .snappy(duration: 0.2), value: isWriting)
    }
}

/// A marker held at an angle, point down.
struct MarkerPen: View {
    var body: some View {
        Canvas { context, size in
            context.translateBy(x: size.width * 0.12, y: size.height * 0.96)
            context.rotate(by: .degrees(28))
            let tip = Path { $0.addLines([.zero, CGPoint(x: -3.5, y: -8), CGPoint(x: 3.5, y: -8)]); $0.closeSubpath() }
            let collar = Path { $0.addLines([CGPoint(x: -3.5, y: -8), CGPoint(x: -6, y: -14), CGPoint(x: 6, y: -14), CGPoint(x: 3.5, y: -8)]); $0.closeSubpath() }
            let barrel = Path(roundedRect: CGRect(x: -6, y: -38, width: 12, height: 24), cornerRadius: 3)
            context.fill(tip, with: .color(Tape.ink))
            context.fill(collar, with: .color(.white))
            context.fill(barrel, with: .color(Tape.pen))
            for part in [collar, barrel] { context.stroke(part, with: .color(Tape.ink), lineWidth: 2) }
        }
        .accessibilityHidden(true)
    }
}

// MARK: Shapes

/// An Erlenmeyer flask whose neck and shoulders keep their size, however long the label gets.
struct FlaskOutline: Shape {
    static let bodyTop: CGFloat = 128

    func path(in rect: CGRect) -> Path {
        let (l, r, t, b, m) = (rect.minX, rect.maxX, rect.minY, rect.maxY, rect.midX)
        return Path { path in
            path.move(to: CGPoint(x: m - 40, y: t + 14))
            path.addLine(to: CGPoint(x: m - 38, y: t + 52))
            path.addQuadCurve(to: CGPoint(x: l + 16, y: t + 168), control: CGPoint(x: m - 58, y: t + 84))
            path.addLine(to: CGPoint(x: l + 2, y: b - 34))
            path.addQuadCurve(to: CGPoint(x: l + 30, y: b), control: CGPoint(x: l - 4, y: b))
            path.addLine(to: CGPoint(x: r - 32, y: b - 1))
            path.addQuadCurve(to: CGPoint(x: r - 2, y: b - 36), control: CGPoint(x: r + 4, y: b - 2))
            path.addLine(to: CGPoint(x: r - 18, y: t + 166))
            path.addQuadCurve(to: CGPoint(x: m + 38, y: t + 51), control: CGPoint(x: m + 58, y: t + 84))
            path.addLine(to: CGPoint(x: m + 40, y: t + 13))
            path.closeSubpath()
        }
    }
}

private struct Liquid: Shape {
    var level: Double
    var animatableData: Double {
        get { level }
        set { level = newValue }
    }

    func path(in rect: CGRect) -> Path {
        let y = rect.maxY - rect.height * level
        return Path { path in
            path.move(to: CGPoint(x: rect.minX, y: y))
            path.addCurve(
                to: CGPoint(x: rect.maxX, y: y - 2), control1: CGPoint(x: rect.width * 0.35, y: y - 12),
                control2: CGPoint(x: rect.width * 0.65, y: y + 12))
            path.addLine(to: CGPoint(x: rect.maxX, y: rect.maxY))
            path.addLine(to: CGPoint(x: rect.minX, y: rect.maxY))
            path.closeSubpath()
        }
    }
}

/// Torn by hand at both ends.
private struct TapeStrip: Shape {
    func path(in rect: CGRect) -> Path {
        let teeth = max(6, Int(rect.height / 16))
        let step = rect.height / CGFloat(teeth)
        return Path { path in
            path.move(to: CGPoint(x: rect.minX + 3, y: rect.minY))
            path.addLine(to: CGPoint(x: rect.maxX - 2, y: rect.minY + 1))
            for tooth in 1...teeth {
                path.addLine(to: CGPoint(x: rect.maxX - (tooth.isMultiple(of: 2) ? 1 : 6), y: rect.minY + CGFloat(tooth) * step))
            }
            path.addLine(to: CGPoint(x: rect.minX + 4, y: rect.maxY - 1))
            for tooth in (0..<teeth).reversed() {
                path.addLine(to: CGPoint(x: rect.minX + (tooth.isMultiple(of: 2) ? 2 : 7), y: rect.minY + CGFloat(tooth) * step))
            }
            path.closeSubpath()
        }
    }
}

private struct RuledLine: Shape {
    func path(in rect: CGRect) -> Path {
        Path { path in
            path.move(to: CGPoint(x: rect.minX, y: rect.midY + 0.5))
            path.addQuadCurve(to: CGPoint(x: rect.maxX, y: rect.midY), control: CGPoint(x: rect.midX, y: rect.minY - 1))
        }
    }
}

/// He looks down at what is being written.
private struct FlaskFace: View {
    let isHappy: Bool

    var body: some View {
        Canvas { context, size in
            let m = size.width / 2
            for side in [-1.0, 1.0] {
                let x = m + side * 21
                let cheek = Path(ellipseIn: CGRect(x: x + side * 11 - 6, y: 19, width: 12, height: 7))
                context.fill(cheek, with: .color(Look.blush.opacity(0.8)))
                if isHappy {
                    let eye = Path { path in
                        path.move(to: CGPoint(x: x - 6, y: 14))
                        path.addQuadCurve(to: CGPoint(x: x + 6, y: 14), control: CGPoint(x: x, y: 4))
                    }
                    context.stroke(eye, with: .color(Look.ink), style: StrokeStyle(lineWidth: 3, lineCap: .round))
                } else {
                    context.fill(Path(ellipseIn: CGRect(x: x - 5.5, y: 4, width: 11, height: 13)), with: .color(Look.ink))
                    context.fill(Path(ellipseIn: CGRect(x: x - 3.5, y: 6, width: 4, height: 4)), with: .color(Look.card))
                }
            }
            let smile = Path { path in
                path.move(to: CGPoint(x: m - 8, y: 22))
                path.addQuadCurve(to: CGPoint(x: m + 8, y: 22), control: CGPoint(x: m, y: isHappy ? 36 : 30))
            }
            context.stroke(smile, with: .color(Look.ink), style: StrokeStyle(lineWidth: 3, lineCap: .round))
        }
    }
}
