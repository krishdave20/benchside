import SwiftUI

/// The app's paper and chalk, from `Look`. The two targets share only the data, so these few are
/// written out again. The Dynamic Island is always black, and gets the chalk.
enum Ink {
    static let page = pair(0xF1F6EC, 0x1D332D)
    static let ink = pair(0x1C2742, 0xF4F1E6)
    static let faint = pair(0x4F5A72, 0xBFCDC3)
    static let liquid = pair(0x7CC4EA, 0x4E93B8)

    private static func pair(_ light: UInt32, _ dark: UInt32) -> Color {
        Color(uiColor: UIColor { traits in
            let hex = traits.userInterfaceStyle == .dark ? dark : light
            return UIColor(
                red: CGFloat(hex >> 16 & 0xFF) / 255, green: CGFloat(hex >> 8 & 0xFF) / 255, blue: CGFloat(hex & 0xFF) / 255,
                alpha: 1)
        })
    }
}

/// Erlen himself, small: a flask drawn by hand, a third full.
struct FlaskMark: View {
    var body: some View {
        Canvas { context, size in
            let (w, h) = (size.width, size.height)
            func at(_ x: CGFloat, _ y: CGFloat) -> CGPoint { CGPoint(x: x * w, y: y * h) }
            var glass = Path()
            glass.move(to: at(0.36, 0.08))
            glass.addLine(to: at(0.37, 0.4))
            glass.addQuadCurve(to: at(0.1, 0.84), control: at(0.24, 0.62))
            glass.addQuadCurve(to: at(0.2, 0.95), control: at(0.06, 0.95))
            glass.addQuadCurve(to: at(0.8, 0.94), control: at(0.5, 0.98))
            glass.addQuadCurve(to: at(0.9, 0.83), control: at(0.95, 0.94))
            glass.addQuadCurve(to: at(0.63, 0.4), control: at(0.75, 0.62))
            glass.addLine(to: at(0.64, 0.08))
            var liquid = context
            liquid.clip(to: Path(CGRect(x: 0, y: h * 0.64, width: w, height: h)))
            liquid.fill(glass, with: .color(Ink.liquid))
            let line = StrokeStyle(lineWidth: max(1.5, w * 0.08), lineCap: .round, lineJoin: .round)
            context.stroke(glass, with: .color(Ink.ink), style: line)
            var rim = Path()
            rim.move(to: at(0.28, 0.07))
            rim.addQuadCurve(to: at(0.72, 0.06), control: at(0.5, 0.1))
            context.stroke(rim, with: .color(Ink.ink), style: line)
        }
        .accessibilityHidden(true)
    }
}
