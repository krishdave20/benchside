import SwiftUI

/// A small ink drawing of a kind of location. Decoration next to a name, so VoiceOver skips it.
struct KindDrawing: View {
    let kind: LocationKind

    var body: some View {
        Canvas { context, size in
            // Drawn on a sheet of 40 by 40.
            let scale = min(size.width, size.height) / 40
            context.translateBy(x: (size.width - 40 * scale) / 2, y: (size.height - 40 * scale) / 2)
            context.scaleBy(x: scale, y: scale)
            draw(Pen(context: context))
        }
        .aspectRatio(1, contentMode: .fit)
        .accessibilityHidden(true)
    }

    private func draw(_ pen: Pen) {
        switch kind {
        case .room:
            pen.box(5, 6, 30, 29, Look.card)
            pen.box(15, 14, 11, 21, Look.agar)
            pen.dot(23, 25, 1.4)
        case .fridge, .freezer:
            pen.box(9, 3, 22, 34, kind == .fridge ? Look.card : Look.liquid)
            pen.line((9, 15), (31, 15))
            pen.line((14, 8), (14, 12))
            pen.line((14, 19), (14, 26))
            // A freezer has frost on the door, so the two differ without color.
            if kind == .freezer {
                for (a, b) in [((23.0, 21.0), (23.0, 31.0)), ((18.7, 23.5), (27.3, 28.5)), ((27.3, 23.5), (18.7, 28.5))] { pen.line(a, b) }
            }
        case .shelf:
            pen.line((4, 5), (4, 36))
            pen.line((36, 5), (36, 36))
            for y in [18.0, 33] { pen.line((4, y), (36, y)) }
            pen.box(9, 9, 8, 9, Look.agar)
            pen.box(21, 23, 11, 10, Look.liquid)
        case .rack:
            for x in [7.0, 16.5, 26] { pen.box(x, 5, 7, 20, Look.liquid) }
            pen.box(3, 17, 34, 16, Look.card)
        case .box:
            pen.box(4, 4, 32, 32, Look.card)
            for (index, spot) in [(12.0, 12.0), (20, 12), (28, 12), (12, 20), (20, 20), (28, 20), (12, 28), (20, 28), (28, 28)].enumerated() {
                pen.ring(spot.0, spot.1, 3, index.isMultiple(of: 3) ? Look.blush : Look.card)
            }
        case .plate:
            pen.box(2, 8, 36, 24, Look.card)
            for x in [8.0, 14, 20, 26, 32] { for y in [14.0, 20, 26] { pen.ring(x, y, 1.9, x < 15 ? Look.agar : Look.card) } }
        case .other:
            pen.box(5, 12, 30, 23, Look.agar)
            pen.line((5, 20), (35, 20))
            pen.line((14, 12), (17, 5))
            pen.line((17, 5), (23, 5))
            pen.line((23, 5), (26, 12))
        }
    }

    private struct Pen {
        let context: GraphicsContext
        private let style = StrokeStyle(lineWidth: 2.4, lineCap: .round, lineJoin: .round)

        init(context: GraphicsContext) { self.context = context }

        func box(_ x: Double, _ y: Double, _ width: Double, _ height: Double, _ color: Color) {
            // One corner is a little off, as if drawn by hand.
            let path = Path { path in
                path.addLines([
                    CGPoint(x: x + 0.6, y: y), CGPoint(x: x + width, y: y + 0.5), CGPoint(x: x + width - 0.5, y: y + height),
                    CGPoint(x: x, y: y + height - 0.4),
                ])
                path.closeSubpath()
            }
            context.fill(path, with: .color(color))
            context.stroke(path, with: .color(Look.ink), style: style)
        }

        func line(_ a: (Double, Double), _ b: (Double, Double)) {
            let path = Path { path in
                path.move(to: CGPoint(x: a.0, y: a.1))
                path.addLine(to: CGPoint(x: b.0, y: b.1))
            }
            context.stroke(path, with: .color(Look.ink), style: style)
        }

        func ring(_ x: Double, _ y: Double, _ radius: Double, _ color: Color) {
            let path = Path(ellipseIn: CGRect(x: x - radius, y: y - radius, width: radius * 2, height: radius * 2))
            context.fill(path, with: .color(color))
            context.stroke(path, with: .color(Look.ink), lineWidth: 1.4)
        }

        func dot(_ x: Double, _ y: Double, _ radius: Double) {
            context.fill(Path(ellipseIn: CGRect(x: x - radius, y: y - radius, width: radius * 2, height: radius * 2)), with: .color(Look.ink))
        }
    }
}
