import SwiftUI

/// Two more for Erlen's shelf, on the same sheet of 100 by 120.
extension Sketch {
    func pipette() {
        let tip = Path { path in
            path.addLines([CGPoint(x: 44, y: 92), CGPoint(x: 56, y: 92), CGPoint(x: 52, y: 117), CGPoint(x: 48, y: 117)])
            path.closeSubpath()
        }
        context.fill(tip, with: .color(Look.liquid))
        stroke(tip)
        let plunger = Path(roundedRect: CGRect(x: 40, y: 2, width: 20, height: 8), cornerRadius: 4)
        stroke(Path { $0.move(to: CGPoint(x: 50, y: 10)); $0.addLine(to: CGPoint(x: 50, y: 20)) }, width: 5)
        context.fill(plunger, with: .color(Look.blush))
        stroke(plunger)
        let body = Path { path in
            path.move(to: CGPoint(x: 32, y: 20))
            path.addLine(to: CGPoint(x: 69, y: 20))
            path.addQuadCurve(to: CGPoint(x: 70, y: 62), control: CGPoint(x: 74, y: 42))
            path.addLine(to: CGPoint(x: 59, y: 92))
            path.addLine(to: CGPoint(x: 41, y: 92))
            path.addLine(to: CGPoint(x: 30, y: 62))
            path.addQuadCurve(to: CGPoint(x: 32, y: 20), control: CGPoint(x: 27, y: 42))
            path.closeSubpath()
        }
        context.fill(body, with: .color(Look.card))
        stroke(body)
        // The hook that rests on a finger.
        stroke(Path { $0.move(to: CGPoint(x: 70, y: 27)); $0.addQuadCurve(to: CGPoint(x: 84, y: 34), control: CGPoint(x: 84, y: 23)) })
        face(x: 50, y: 52)
    }

    func centrifuge() {
        for x in [26.0, 74] { stroke(Path { $0.move(to: CGPoint(x: x, y: 108)); $0.addLine(to: CGPoint(x: x, y: 115)) }, width: 5) }
        let lid = Path { path in
            path.move(to: CGPoint(x: 13, y: 48))
            path.addQuadCurve(to: CGPoint(x: 87, y: 47), control: CGPoint(x: 50, y: 8))
            path.closeSubpath()
        }
        context.fill(lid, with: .color(Look.liquid))
        stroke(lid)
        let body = SketchBox(corner: 14).path(in: CGRect(x: 7, y: 47, width: 86, height: 62))
        context.fill(body, with: .color(Look.card))
        stroke(body)
        for x in [70.0, 80] {
            let button = Path(ellipseIn: CGRect(x: x - 3, y: 96, width: 6, height: 6))
            context.fill(button, with: .color(Look.agar))
            stroke(button, width: 1.5)
        }
        face(x: 50, y: 78)
    }
}
