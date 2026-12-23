import SwiftUI

// The goggles and the hat are the same drawings as on the website.
extension Sketch {
    func goggles() {
        stroke(Path { path in
            path.move(to: CGPoint(x: 20, y: 80)); path.addLine(to: CGPoint(x: 30, y: 82))
            path.move(to: CGPoint(x: 70, y: 82)); path.addLine(to: CGPoint(x: 80, y: 80))
            path.move(to: CGPoint(x: 48, y: 83))
            path.addQuadCurve(to: CGPoint(x: 52, y: 83), control: CGPoint(x: 50, y: 81))
        })
        for x in [28.0, 52] {
            let lens = Path(roundedRect: CGRect(x: x, y: 76, width: 20, height: 17), cornerRadius: 7)
            context.fill(lens, with: .color(Look.card.opacity(0.35)))
            stroke(lens)
        }
    }

    func partyHat() {
        let hat = Path { path in
            path.move(to: CGPoint(x: 34, y: 6))
            path.addLine(to: CGPoint(x: 50, y: -34))
            path.addLine(to: CGPoint(x: 66, y: 6))
            path.closeSubpath()
        }
        context.fill(hat, with: .color(Look.highlighter))
        stroke(hat)
        stroke(Path { path in
            path.move(to: CGPoint(x: 41, y: -10)); path.addLine(to: CGPoint(x: 58, y: -14))
            path.move(to: CGPoint(x: 37, y: 0)); path.addLine(to: CGPoint(x: 62, y: -4))
        })
        let bobble = Path(ellipseIn: CGRect(x: 45, y: -40, width: 10, height: 10))
        context.fill(bobble, with: .color(Look.accent))
        stroke(bobble)
    }
}
