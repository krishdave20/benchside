import SwiftUI

extension FlaskOutfit {
    /// Where it sits on the drawing of the flask, which is 100 wide and 120 high.
    var box: CGRect {
        switch self {
        case .none: .zero
        case .goggles: CGRect(x: 17, y: 72, width: 66, height: 25)
        case .partyHat: CGRect(x: 31, y: -43, width: 38, height: 53)
        case .labCoat: CGRect(x: 4, y: 41, width: 92, height: 75)
        }
    }
}

/// The goggles, the hat or the coat by themselves, the same drawing as on the flask.
struct GearDrawing: View {
    let gear: FlaskOutfit
    let scale: CGFloat
    /// Not on Erlen. Only the coat looks different then.
    var isHung = false

    var body: some View {
        Canvas { context, _ in
            context.scaleBy(x: scale, y: scale)
            context.translateBy(x: -gear.box.minX, y: -gear.box.minY)
            let sketch = Sketch(
                context: context, line: Look.ink, mood: .calm, time: 1, outfit: gear, flaskLiquid: Look.liquid)
            switch gear {
            case .none: break
            case .goggles: sketch.goggles()
            case .partyHat: sketch.partyHat()
            case .labCoat: sketch.labCoat(isHung: isHung)
            }
        }
        .frame(width: gear.box.width * scale, height: gear.box.height * scale)
    }
}

/// A little bottle of one liquid. Its dropper is drawn apart, because it comes out.
struct DropperBottle: View {
    let color: Color
    nonisolated static let size = CGSize(width: 36, height: 40)

    var body: some View {
        Canvas { context, _ in
            let glass = Path { path in
                path.move(to: CGPoint(x: 13, y: 3))
                path.addLine(to: CGPoint(x: 13, y: 9))
                path.addQuadCurve(to: CGPoint(x: 3, y: 18), control: CGPoint(x: 3, y: 10))
                path.addLine(to: CGPoint(x: 3, y: 34))
                path.addQuadCurve(to: CGPoint(x: 7, y: 38), control: CGPoint(x: 3, y: 38))
                path.addLine(to: CGPoint(x: 29, y: 38))
                path.addQuadCurve(to: CGPoint(x: 33, y: 34), control: CGPoint(x: 33, y: 38))
                path.addLine(to: CGPoint(x: 33, y: 18))
                path.addQuadCurve(to: CGPoint(x: 23, y: 9), control: CGPoint(x: 33, y: 10))
                path.addLine(to: CGPoint(x: 23, y: 3))
                path.closeSubpath()
            }
            context.fill(glass, with: .color(Look.card))
            var inside = context
            inside.clip(to: glass)
            inside.fill(Path(CGRect(x: 0, y: 19, width: 36, height: 21)), with: .color(color))
            context.stroke(glass, with: .color(Look.ink), style: StrokeStyle(lineWidth: Look.line, lineJoin: .round))
        }
        .frame(width: Self.size.width, height: Self.size.height)
    }
}

/// The dropper, with some of the liquid in its glass.
struct Dropper: View {
    let color: Color
    nonisolated static let size = CGSize(width: 16, height: 58)

    var body: some View {
        Canvas { context, _ in
            let glass = Path { path in
                path.move(to: CGPoint(x: 5, y: 22))
                path.addLine(to: CGPoint(x: 5, y: 45))
                path.addLine(to: CGPoint(x: 7.5, y: 56))
                path.addLine(to: CGPoint(x: 8.5, y: 56))
                path.addLine(to: CGPoint(x: 11, y: 45))
                path.addLine(to: CGPoint(x: 11, y: 22))
                path.closeSubpath()
            }
            context.fill(glass, with: .color(Look.card))
            var inside = context
            inside.clip(to: glass)
            inside.fill(Path(CGRect(x: 0, y: 32, width: 16, height: 26)), with: .color(color))
            let line = StrokeStyle(lineWidth: 2, lineCap: .round, lineJoin: .round)
            context.stroke(glass, with: .color(Look.ink), style: line)
            let bulb = Path(roundedRect: CGRect(x: 3, y: 1.5, width: 10, height: 17), cornerRadius: 5)
            let collar = Path(roundedRect: CGRect(x: 1.5, y: 17, width: 13, height: 6), cornerRadius: 2)
            for part in [bulb, collar] {
                context.fill(part, with: .color(Look.blush))
                context.stroke(part, with: .color(Look.ink), style: line)
            }
        }
        .frame(width: Self.size.width, height: Self.size.height)
    }
}
