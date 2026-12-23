import SwiftUI

extension Sketch {
    func liquid(in glass: Path, top: Double, color: Color, stir: StirMoment = StirMoment()) {
        var inside = context
        inside.clip(to: glass)
        let height = mood == .listening ? 3.0 : 1.2
        let speed = mood == .listening ? 6.0 : 1.5
        let surface = Path { path in
            path.move(to: CGPoint(x: 0, y: 120))
            for x in stride(from: 0.0, through: 100, by: 4) {
                path.addLine(to: CGPoint(x: x, y: top + stir.slope * (x - 50) + height * sin(x / 9 + time * speed)))
            }
            path.addLine(to: CGPoint(x: 100, y: 120))
            path.closeSubpath()
        }
        if let old = stir.oldColor, stir.spread < 1 {
            inside.fill(surface, with: .color(old))
            swirl(color, in: surface, spread: stir.spread, context: inside)
        } else {
            inside.fill(surface, with: .color(color))
        }
        guard mood == .listening || mood == .thinking || mood == .happy else { return }
        for (index, x) in [22.0, 77, 70].enumerated() {
            let rise = (time * 0.6 + Double(index) / 3).truncatingRemainder(dividingBy: 1)
            let size = 3.0 + Double(index)
            let bubble = Path(ellipseIn: CGRect(x: x, y: 112 - rise * (112 - top), width: size, height: size))
            inside.stroke(bubble, with: .color(line.opacity(0.7)), lineWidth: 1.5)
        }
    }

    /// The new color turns through the old one until there is nothing else left.
    private func swirl(_ color: Color, in surface: Path, spread: Double, context: GraphicsContext) {
        var mix = context
        mix.clip(to: surface)
        for arm in [0.0, .pi] {
            let trail = Path { path in
                path.addLines(stride(from: 0.0, through: 1, by: 0.04).map { along in
                    let angle = arm + along * 7 - spread * 6
                    let reach = along * (14 + 40 * spread)
                    return CGPoint(x: 50 + reach * 1.1 * cos(angle), y: 90 + reach * 0.6 * sin(angle))
                })
            }
            let width = 4 + 50 * spread * spread
            mix.stroke(trail, with: .color(color), style: StrokeStyle(lineWidth: width, lineCap: .round, lineJoin: .round))
        }
    }
}
