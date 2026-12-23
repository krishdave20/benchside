import SwiftUI

extension Look {
    /// The plunger. Ink goes around it, so each one stands out from the paper and from the board.
    static func plunger(_ color: Pipette.Color?) -> Color {
        switch color {
        case .red: pair(0xD9483B, 0xE0685C)
        case .orange: pair(0xF08A2E, 0xF2A24F)
        case .yellow: pair(0xF7CF3D, 0xFFD94F)
        case .green: pair(0x4FAE62, 0x6CC57C)
        case .blue: pair(0x3F8FD2, 0x63AEEA)
        case .purple: pair(0x8F62C4, 0xAE88DE)
        case .pink: pair(0xEF8DB4, 0xF5A5C5)
        case .gray: pair(0x9AA3AE, 0xB4BDB9)
        case nil: card
        }
    }
}

/// A pipette in ink, standing up, with its plunger in the color the person chose. The words beside
/// it say everything it shows, so VoiceOver skips it.
struct PipetteDrawing: View {
    let color: Pipette.Color?

    /// The size it is drawn at. It is scaled to whatever room it gets.
    private static let size = CGSize(width: 28, height: 72)

    var body: some View {
        Canvas { context, room in
            let scale = min(room.width / Self.size.width, room.height / Self.size.height)
            context.translateBy(
                x: (room.width - Self.size.width * scale) / 2, y: (room.height - Self.size.height * scale) / 2)
            context.scaleBy(x: scale, y: scale)
            let pen = StrokeStyle(lineWidth: 2.6, lineCap: .round, lineJoin: .round)
            func part(_ path: Path, _ fill: Color) {
                context.fill(path, with: .color(fill))
                context.stroke(path, with: .color(Look.ink), style: pen)
            }
            part(Self.tip, Look.card)
            part(Self.rod, Look.plunger(color))
            part(Self.button, Look.plunger(color))
            part(Self.hook, Look.card)
            part(Self.handle, Look.card)
        }
        .aspectRatio(Self.size.width / Self.size.height, contentMode: .fit)
        .accessibilityHidden(true)
    }

    // No two sides quite match, like everything else that is drawn by hand.
    private static let button = Path { path in
        path.move(to: CGPoint(x: 6, y: 3))
        path.addQuadCurve(to: CGPoint(x: 20, y: 2.4), control: CGPoint(x: 13, y: 0.8))
        path.addQuadCurve(to: CGPoint(x: 19.6, y: 9), control: CGPoint(x: 22, y: 6))
        path.addQuadCurve(to: CGPoint(x: 6.4, y: 9.2), control: CGPoint(x: 13, y: 10.4))
        path.addQuadCurve(to: CGPoint(x: 6, y: 3), control: CGPoint(x: 4, y: 6))
        path.closeSubpath()
    }
    private static let rod = Path(CGRect(x: 10, y: 8.5, width: 6.2, height: 10))
    private static let hook = Path { path in
        path.move(to: CGPoint(x: 19, y: 19))
        path.addQuadCurve(to: CGPoint(x: 26, y: 23), control: CGPoint(x: 25.5, y: 18))
        path.addQuadCurve(to: CGPoint(x: 19, y: 25), control: CGPoint(x: 23, y: 25.4))
        path.closeSubpath()
    }
    private static let handle = Path { path in
        path.move(to: CGPoint(x: 6, y: 18))
        path.addQuadCurve(to: CGPoint(x: 20, y: 17.6), control: CGPoint(x: 13, y: 15.8))
        path.addQuadCurve(to: CGPoint(x: 17, y: 46), control: CGPoint(x: 21, y: 34))
        path.addLine(to: CGPoint(x: 9.4, y: 46.4))
        path.addQuadCurve(to: CGPoint(x: 6, y: 18), control: CGPoint(x: 5, y: 34))
        path.closeSubpath()
    }
    private static let tip = Path { path in
        path.move(to: CGPoint(x: 10, y: 46))
        path.addLine(to: CGPoint(x: 16.4, y: 46))
        path.addLine(to: CGPoint(x: 14.2, y: 69))
        path.addLine(to: CGPoint(x: 12.4, y: 69.4))
        path.closeSubpath()
    }
}
