import SwiftUI

// The goggles and the hat are the same drawings as on the website. The coat is only here.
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

    /// Worn open, so that the face and the liquid still show. On its hook nobody is in it, so the
    /// lining does.
    func labCoat(isHung: Bool = false) {
        if isHung {
            let lining = Path { path in
                path.addLines([
                    CGPoint(x: 39, y: 43), CGPoint(x: 61, y: 43), CGPoint(x: 72, y: 84), CGPoint(x: 70, y: 110),
                    CGPoint(x: 30, y: 110), CGPoint(x: 28, y: 84),
                ])
                path.closeSubpath()
            }
            context.fill(lining, with: .color(Look.grid))
            stroke(lining)
        }
        let left = Path { path in
            path.move(to: CGPoint(x: 39, y: 43))
            path.addLine(to: CGPoint(x: 9, y: 98))
            path.addQuadCurve(to: CGPoint(x: 18, y: 114), control: CGPoint(x: 3, y: 113))
            path.addLine(to: CGPoint(x: 31, y: 114))
            path.addLine(to: CGPoint(x: 29, y: 84))
            path.addLine(to: CGPoint(x: 45, y: 57))
            path.closeSubpath()
        }
        let right = Path { path in
            path.move(to: CGPoint(x: 61, y: 43))
            path.addLine(to: CGPoint(x: 91, y: 97))
            path.addQuadCurve(to: CGPoint(x: 83, y: 113), control: CGPoint(x: 97, y: 112))
            path.addLine(to: CGPoint(x: 69, y: 113))
            path.addLine(to: CGPoint(x: 71, y: 84))
            path.addLine(to: CGPoint(x: 55, y: 57))
            path.closeSubpath()
        }
        let lapels = Path { path in
            path.addLines([CGPoint(x: 39, y: 43), CGPoint(x: 46, y: 56), CGPoint(x: 35, y: 70), CGPoint(x: 30, y: 59)])
            path.closeSubpath()
            path.addLines([CGPoint(x: 61, y: 43), CGPoint(x: 54, y: 56), CGPoint(x: 65, y: 70), CGPoint(x: 70, y: 59)])
            path.closeSubpath()
        }
        // The pen goes in before the pocket, which covers its lower end.
        let pen = Path { $0.move(to: CGPoint(x: 81, y: 90)); $0.addLine(to: CGPoint(x: 81, y: 98)) }
        let pocket = Path(roundedRect: CGRect(x: 75, y: 95, width: 12, height: 11), cornerRadius: 2)
        for part in [left, right, lapels] {
            context.fill(part, with: .color(Look.card))
            stroke(part)
        }
        context.stroke(pen, with: .color(Look.signal), style: StrokeStyle(lineWidth: 3, lineCap: .round))
        context.fill(pocket, with: .color(Look.card))
        stroke(pocket, width: 2)
        for y in [97.0, 106] {
            context.fill(Path(ellipseIn: CGRect(x: 23, y: y, width: 3.4, height: 3.4)), with: .color(line))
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
        context.fill(bobble, with: .color(Look.signal))
        stroke(bobble)
    }
}
