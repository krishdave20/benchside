import SwiftUI

/// The one place colors and type are set. Light is a page of engineering paper, dark is a
/// chalkboard. See `docs/DESIGN.md`.
enum Look {
    static let page = pair(0xF1F6EC, 0x1D332D)
    static let card = pair(0xFFFFFF, 0x274239)
    static let ink = pair(0x1C2742, 0xF4F1E6)
    static let faintInk = pair(0x4F5A72, 0xBFCDC3)
    static let grid = pair(0xD3E3CF, 0x29443B)
    static let margin = pair(0xF0B4B0, 0x4A5F52)
    /// Buttons and anything that can be pressed. The person picks it, in `AccentChoice`.
    static var accent: Color { Accent.shared.choice.color }
    /// The microphone, the listening sign and the drawings. These look the same whatever is picked.
    static let signal = pair(0xBF3D17, 0xFFD666)
    /// Text on top of `accent` or `signal`.
    static let onAccent = pair(0xFFFFFF, 0x1D332D)
    static let highlighter = pair(0xFFE45C, 0x6B6A2C)
    static let liquid = pair(0x7CC4EA, 0x4E93B8)
    static let agar = pair(0xF6CF87, 0xA5803F)
    static let blush = pair(0xF59B9B, 0xD98484)
    static let leaf = pair(0x9CCB8F, 0x5E8F66)

    static let line: CGFloat = 2.5

    /// Titles look like a textbook. Numbers are rounded, and body text is the standard face.
    static func title(_ style: Font.TextStyle = .title) -> Font { .system(style, design: .serif, weight: .bold) }
    static func number(_ style: Font.TextStyle) -> Font { .system(style, design: .rounded, weight: .bold) }

    static func pair(_ light: UInt32, _ dark: UInt32) -> Color {
        Color(uiColor: UIColor { $0.userInterfaceStyle == .dark ? UIColor(hex: dark) : UIColor(hex: light) })
    }
}

private extension UIColor {
    convenience init(hex: UInt32) {
        self.init(
            red: CGFloat(hex >> 16 & 0xFF) / 255, green: CGFloat(hex >> 8 & 0xFF) / 255,
            blue: CGFloat(hex & 0xFF) / 255, alpha: 1)
    }
}

/// A box somebody drew by hand: the sides bow a little and no two corners match.
struct SketchBox: Shape {
    var corner: CGFloat = 20

    func path(in rect: CGRect) -> Path {
        let c = min(corner, rect.width / 2, rect.height / 2)
        let bow = min(2, rect.height / 40)
        let (l, r, t, b) = (rect.minX, rect.maxX, rect.minY, rect.maxY)
        var path = Path()
        path.move(to: CGPoint(x: l + c, y: t + bow))
        path.addQuadCurve(to: CGPoint(x: r - c * 0.8, y: t), control: CGPoint(x: rect.midX, y: t - bow))
        path.addQuadCurve(to: CGPoint(x: r, y: t + c), control: CGPoint(x: r, y: t))
        path.addQuadCurve(to: CGPoint(x: r - bow, y: b - c * 0.8), control: CGPoint(x: r + bow, y: rect.midY))
        path.addQuadCurve(to: CGPoint(x: r - c, y: b), control: CGPoint(x: r - bow, y: b))
        path.addQuadCurve(to: CGPoint(x: l + c * 0.8, y: b - bow), control: CGPoint(x: rect.midX, y: b + bow))
        path.addQuadCurve(to: CGPoint(x: l, y: b - c), control: CGPoint(x: l, y: b))
        path.addQuadCurve(to: CGPoint(x: l + bow, y: t + c * 0.8), control: CGPoint(x: l - bow, y: rect.midY))
        path.addQuadCurve(to: CGPoint(x: l + c, y: t + bow), control: CGPoint(x: l + bow, y: t + bow))
        path.closeSubpath()
        return path
    }
}

/// Grid paper or chalkboard, behind every screen.
struct PageBackground: View {
    @AppStorage(PaperStyle.key) private var paper = PaperStyle.grid

    var body: some View {
        // Read here, not in the drawing code, so a new choice redraws the page.
        let paper = paper
        Canvas { context, size in
            context.fill(Path(CGRect(origin: .zero, size: size)), with: .color(Look.page))
            let columns = stride(from: 0, through: size.width, by: 22)
            let rows = stride(from: 0, through: size.height, by: 22)
            switch paper {
            case .grid, .lined:
                var lines = Path()
                for x in columns where paper == .grid {
                    lines.move(to: CGPoint(x: x, y: 0))
                    lines.addLine(to: CGPoint(x: x, y: size.height))
                }
                for y in rows {
                    lines.move(to: CGPoint(x: 0, y: y))
                    lines.addLine(to: CGPoint(x: size.width, y: y))
                }
                context.stroke(lines, with: .color(Look.grid), lineWidth: 1)
            case .dots:
                var dots = Path()
                for x in columns {
                    for y in rows { dots.addEllipse(in: CGRect(x: x - 1.5, y: y - 1.5, width: 3, height: 3)) }
                }
                context.fill(dots, with: .color(Look.grid))
            }
            let margin = Path(CGRect(x: 9, y: -2, width: 0.5, height: size.height + 4))
            context.stroke(margin, with: .color(Look.margin), lineWidth: 1.5)
        }
        .ignoresSafeArea()
        .accessibilityHidden(true)
    }
}

extension EnvironmentValues {
    /// True during a bench session. Buttons are then larger, for gloves.
    @Entry var atBench = false
}

/// A hand-drawn outline button.
struct InkButtonStyle: ButtonStyle {
    var isProminent = false
    @Environment(\.atBench) private var atBench
    /// Read so that a button on a page that is already open changes color too.
    @AppStorage(AccentChoice.key) private var accent = AccentChoice.rust

    func makeBody(configuration: Configuration) -> some View {
        let accent = accent.color
        configuration.label
            .font(.system(atBench ? .title3 : .headline, design: .rounded, weight: .bold))
            // For words that need a second line: they stay clear of the outline, and in the middle.
            .multilineTextAlignment(.center)
            .padding(.horizontal, 18)
            .padding(.vertical, 8)
            .frame(minHeight: atBench ? 64 : 48)
            .foregroundStyle(isProminent ? Look.onAccent : Look.ink)
            .background(isProminent ? accent : Look.card, in: SketchBox(corner: 16))
            .overlay { SketchBox(corner: 16).stroke(Look.ink, lineWidth: Look.line) }
            .contentShape(Rectangle())
            .opacity(configuration.isPressed ? 0.75 : 1)
            .scaleEffect(configuration.isPressed ? 0.98 : 1)
            .animation(.snappy(duration: 0.15), value: configuration.isPressed)
    }
}

extension View {
    /// A sheet of paper taped to the page.
    func sketchCard() -> some View {
        padding(18)
            .frame(maxWidth: .infinity, alignment: .leading)
            .background(Look.card, in: SketchBox())
            .overlay { SketchBox().stroke(Look.ink, lineWidth: Look.line) }
    }

    /// A swipe of highlighter under the lower half of a number.
    func highlighted() -> some View {
        background(alignment: .bottom) {
            GeometryReader { box in
                Path { path in
                    let (w, h) = (box.size.width, box.size.height)
                    path.move(to: CGPoint(x: -6, y: h * 0.55))
                    path.addLine(to: CGPoint(x: w + 8, y: h * 0.47))
                    path.addLine(to: CGPoint(x: w + 4, y: h * 0.92))
                    path.addLine(to: CGPoint(x: -3, y: h * 0.97))
                    path.closeSubpath()
                }
                .fill(Look.highlighter)
            }
            .accessibilityHidden(true)
        }
    }
}
