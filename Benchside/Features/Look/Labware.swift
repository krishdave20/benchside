import SwiftUI

/// The drawn labware. Decoration only: VoiceOver skips it, and nothing depends on seeing it.
struct Labware: View {
    enum Kind { case flask, tube, timer, clipboard, plate, bottle }
    enum Mood { case calm, listening, talking, thinking, unsure, happy, asleep }

    let kind: Kind
    var mood: Mood = .calm
    /// The outline. Changes where the drawing sits on a colored panel.
    var line: Color = Look.ink
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    /// For small drawings in a list. Twenty of them blinking would be a distraction.
    var isStill = false
    /// Nil wears what was chosen in Settings. Only the flask dresses up.
    var outfit: FlaskOutfit?
    @AppStorage(FlaskOutfit.key) private var chosenOutfit = FlaskOutfit.none
    @AppStorage(FlaskLiquid.key) private var liquid = FlaskLiquid.copperSulfate

    /// Resting drawings only blink, so they redraw less often and save battery.
    private var isLively: Bool { mood == .listening || mood == .talking || mood == .thinking }

    var body: some View {
        // The clock drives small movements: a blink, a wave, a bubble. A still picture is drawn
        // at a moment when the eyes are open.
        let (wearing, color) = (outfit ?? chosenOutfit, liquid.color)
        TimelineView(.animation(minimumInterval: isLively ? 1 / 20 : 1 / 8, paused: reduceMotion || isStill)) { clock in
            let time = reduceMotion || isStill ? 1 : clock.date.timeIntervalSinceReferenceDate.truncatingRemainder(dividingBy: 1000)
            Canvas { context, size in
                let scale = min(size.width / 100, size.height / 120)
                context.translateBy(x: (size.width - 100 * scale) / 2, y: (size.height - 120 * scale) / 2)
                context.scaleBy(x: scale, y: scale)
                Sketch(context: context, line: line, mood: mood, time: time, outfit: wearing, flaskLiquid: color)
                    .draw(kind)
            }
        }
        .aspectRatio(100 / 120, contentMode: .fit)
        .rotationEffect(.degrees(mood == .listening ? 6 : 0), anchor: .bottom)
        .animation(reduceMotion ? nil : .bouncy, value: mood)
        .accessibilityHidden(true)
    }
}

/// Draws on a sheet 100 wide and 120 high. What the flask wears is in `Labware+Outfits.swift`.
struct Sketch {
    let context: GraphicsContext
    let line: Color
    let mood: Labware.Mood
    let time: Double
    let outfit: FlaskOutfit
    let flaskLiquid: Color

    func draw(_ kind: Labware.Kind) {
        switch kind {
        case .flask where outfit == .partyHat:
            // The hat needs headroom, so the flask under it is a little smaller.
            var smaller = context
            smaller.translateBy(x: 50, y: 120)
            smaller.scaleBy(x: 0.72, y: 0.72)
            smaller.translateBy(x: -50, y: -120)
            let sketch = Sketch(
                context: smaller, line: line, mood: mood, time: time, outfit: outfit, flaskLiquid: flaskLiquid)
            sketch.flask()
            sketch.partyHat()
        case .flask: flask()
        case .tube: tube()
        case .timer: timer()
        case .clipboard: clipboard()
        case .plate: plate()
        case .bottle: bottle()
        }
    }

    // MARK: Objects

    private func flask() {
        var glass = Path()
        glass.move(to: CGPoint(x: 38, y: 12))
        glass.addLine(to: CGPoint(x: 39, y: 43))
        glass.addLine(to: CGPoint(x: 9, y: 98))
        glass.addQuadCurve(to: CGPoint(x: 18, y: 114), control: CGPoint(x: 3, y: 113))
        glass.addLine(to: CGPoint(x: 83, y: 113))
        glass.addQuadCurve(to: CGPoint(x: 91, y: 97), control: CGPoint(x: 97, y: 112))
        glass.addLine(to: CGPoint(x: 61, y: 43))
        glass.addLine(to: CGPoint(x: 62, y: 12))
        glass.closeSubpath()
        context.fill(glass, with: .color(Look.card))
        liquid(in: glass, top: 64, color: flaskLiquid)
        stroke(glass)
        rim(CGRect(x: 32, y: 5, width: 36, height: 9))
        ticks([(67, 60), (72, 70)])
        // Under the face, so the eyes still show what the flask is doing.
        if outfit == .goggles { goggles() }
        face(x: 50, y: 88)
    }

    private func tube() {
        var body = Path()
        body.move(to: CGPoint(x: 28, y: 24))
        body.addLine(to: CGPoint(x: 29, y: 74))
        body.addQuadCurve(to: CGPoint(x: 50, y: 116), control: CGPoint(x: 33, y: 108))
        body.addQuadCurve(to: CGPoint(x: 71, y: 74), control: CGPoint(x: 67, y: 108))
        body.addLine(to: CGPoint(x: 72, y: 24))
        body.closeSubpath()
        context.fill(body, with: .color(Look.card))
        liquid(in: body, top: 48, color: Look.liquid)
        stroke(body)
        rim(CGRect(x: 23, y: 16, width: 54, height: 9))
        // The lid, open on its hinge.
        stroke(Path { $0.move(to: CGPoint(x: 77, y: 18)); $0.addQuadCurve(to: CGPoint(x: 84, y: 8), control: CGPoint(x: 86, y: 16)) })
        rim(CGRect(x: 80, y: 1, width: 9, height: 20))
        face(x: 50, y: 74)
    }

    private func timer() {
        let feet = Path { path in
            path.move(to: CGPoint(x: 28, y: 104)); path.addLine(to: CGPoint(x: 20, y: 115))
            path.move(to: CGPoint(x: 72, y: 104)); path.addLine(to: CGPoint(x: 80, y: 115))
        }
        stroke(feet)
        rim(CGRect(x: 42, y: 8, width: 16, height: 12))
        let dial = Path(ellipseIn: CGRect(x: 10, y: 20, width: 80, height: 88))
        context.fill(dial, with: .color(Look.agar))
        stroke(dial)
        let glass = Path(ellipseIn: CGRect(x: 19, y: 30, width: 62, height: 68))
        context.fill(glass, with: .color(Look.card))
        stroke(glass, width: 2)
        // One lap a minute. It is a drawing, not a countdown.
        let angle = time / 60 * 2 * .pi - .pi / 2
        let hand = Path { path in
            path.move(to: CGPoint(x: 50 + 20 * cos(angle), y: 64 + 22 * sin(angle)))
            path.addLine(to: CGPoint(x: 50 + 27 * cos(angle), y: 64 + 30 * sin(angle)))
        }
        context.stroke(hand, with: .color(Look.accent), style: StrokeStyle(lineWidth: 4, lineCap: .round))
        face(x: 50, y: 64)
    }

    private func clipboard() {
        let board = SketchBox(corner: 9).path(in: CGRect(x: 13, y: 14, width: 74, height: 100))
        context.fill(board, with: .color(Look.agar))
        stroke(board)
        let sheet = SketchBox(corner: 4).path(in: CGRect(x: 21, y: 26, width: 58, height: 80))
        context.fill(sheet, with: .color(Look.card))
        stroke(sheet, width: 2)
        rim(CGRect(x: 34, y: 7, width: 32, height: 15))
        for (y, end) in [(38.0, 71.0), (47, 62)] {
            stroke(Path { $0.move(to: CGPoint(x: 29, y: y)); $0.addLine(to: CGPoint(x: end, y: y)) }, width: 2)
        }
        face(x: 50, y: 74)
    }

    private func plate() {
        let dish = Path(ellipseIn: CGRect(x: 5, y: 18, width: 90, height: 92))
        context.fill(dish, with: .color(Look.card))
        stroke(dish)
        let agar = Path(ellipseIn: CGRect(x: 12, y: 25, width: 76, height: 78))
        context.fill(agar, with: .color(Look.agar))
        stroke(agar, width: 2)
        for (x, y, r) in [(30.0, 42.0, 3.5), (45, 34, 2.5), (66, 38, 4), (77, 56, 3), (24, 60, 2.5), (31, 86, 3), (64, 91, 3.5)] {
            let colony = Path(ellipseIn: CGRect(x: x - r, y: y - r, width: r * 2, height: r * 2))
            context.fill(colony, with: .color(Look.card))
            stroke(colony, width: 1.5)
        }
        face(x: 50, y: 64)
    }

    private func bottle() {
        let glass = Path { path in
            path.move(to: CGPoint(x: 37, y: 24))
            path.addLine(to: CGPoint(x: 37, y: 32))
            path.addQuadCurve(to: CGPoint(x: 17, y: 52), control: CGPoint(x: 17, y: 35))
            path.addLine(to: CGPoint(x: 16, y: 106))
            path.addQuadCurve(to: CGPoint(x: 24, y: 115), control: CGPoint(x: 16, y: 115))
            path.addLine(to: CGPoint(x: 77, y: 114))
            path.addQuadCurve(to: CGPoint(x: 84, y: 105), control: CGPoint(x: 85, y: 114))
            path.addLine(to: CGPoint(x: 83, y: 52))
            path.addQuadCurve(to: CGPoint(x: 63, y: 32), control: CGPoint(x: 83, y: 36))
            path.addLine(to: CGPoint(x: 63, y: 24))
            path.closeSubpath()
        }
        context.fill(glass, with: .color(Look.card))
        liquid(in: glass, top: 50, color: Look.liquid)
        stroke(glass)
        let cap = Path(roundedRect: CGRect(x: 32, y: 7, width: 36, height: 17), cornerRadius: 4)
        context.fill(cap, with: .color(Look.blush))
        stroke(cap)
        for x in [41.0, 50, 59] {
            stroke(Path { $0.move(to: CGPoint(x: x, y: 12)); $0.addLine(to: CGPoint(x: x, y: 19)) }, width: 1.5)
        }
        // The label, which is the point of the whole feature.
        let label = SketchBox(corner: 5).path(in: CGRect(x: 23, y: 60, width: 54, height: 42))
        context.fill(label, with: .color(Look.card))
        stroke(label, width: 2)
        face(x: 50, y: 82)
    }

    // MARK: Parts

    func stroke(_ path: Path, width: CGFloat = 3) {
        context.stroke(path, with: .color(line), style: StrokeStyle(lineWidth: width, lineCap: .round, lineJoin: .round))
    }

    private func rim(_ rect: CGRect) {
        let shape = Path(roundedRect: rect, cornerRadius: 4)
        context.fill(shape, with: .color(Look.card))
        stroke(shape)
    }

    private func ticks(_ marks: [(Double, Double)]) {
        for (x, y) in marks {
            stroke(Path { $0.move(to: CGPoint(x: x - 7, y: y)); $0.addLine(to: CGPoint(x: x, y: y)) }, width: 2)
        }
    }

    private func liquid(in glass: Path, top: Double, color: Color) {
        var inside = context
        inside.clip(to: glass)
        let height = mood == .listening ? 3.0 : 1.2
        let speed = mood == .listening ? 6.0 : 1.5
        let surface = Path { path in
            path.move(to: CGPoint(x: 0, y: 120))
            for x in stride(from: 0.0, through: 100, by: 4) {
                path.addLine(to: CGPoint(x: x, y: top + height * sin(x / 9 + time * speed)))
            }
            path.addLine(to: CGPoint(x: 100, y: 120))
            path.closeSubpath()
        }
        inside.fill(surface, with: .color(color))
        guard mood == .listening || mood == .thinking || mood == .happy else { return }
        for (index, x) in [22.0, 77, 70].enumerated() {
            let rise = (time * 0.6 + Double(index) / 3).truncatingRemainder(dividingBy: 1)
            let size = 3.0 + Double(index)
            let bubble = Path(ellipseIn: CGRect(x: x, y: 112 - rise * (112 - top), width: size, height: size))
            inside.stroke(bubble, with: .color(line.opacity(0.7)), lineWidth: 1.5)
        }
    }

    private func face(x: Double, y: Double) {
        let isBlinking = time.truncatingRemainder(dividingBy: 4.3) < 0.14
        for side in [-1.0, 1] {
            let eye = CGPoint(x: x + side * 9, y: y - 4)
            if mood == .asleep || isBlinking {
                arc(from: CGPoint(x: eye.x - 4, y: eye.y), to: CGPoint(x: eye.x + 4, y: eye.y), dip: 2.5)
            } else {
                let size = mood == .listening ? 6.4 : 5.4
                let up = mood == .thinking ? 2.0 : 0
                context.fill(
                    Path(ellipseIn: CGRect(x: eye.x - size / 2 + up, y: eye.y - size / 2 - up, width: size, height: size)),
                    with: .color(line))
                context.fill(
                    Path(ellipseIn: CGRect(x: eye.x - 0.2 + up, y: eye.y - 2 - up, width: 1.7, height: 1.7)),
                    with: .color(Look.card))
            }
            context.fill(
                Path(ellipseIn: CGRect(x: x + side * 15.5 - 2.5, y: y, width: 5, height: 3.2)),
                with: .color(Look.blush.opacity(0.7)))
        }
        if mood == .unsure {
            stroke(Path { $0.move(to: CGPoint(x: x + 6, y: y - 11)); $0.addLine(to: CGPoint(x: x + 12, y: y - 13)) }, width: 2.5)
        }
        mouth(x: x, y: y + 1.5)
    }

    private func mouth(x: Double, y: Double) {
        switch mood {
        case .calm: arc(from: CGPoint(x: x - 3, y: y), to: CGPoint(x: x + 3, y: y), dip: 4)
        case .happy: arc(from: CGPoint(x: x - 4, y: y), to: CGPoint(x: x + 4, y: y), dip: 6)
        case .thinking, .asleep: arc(from: CGPoint(x: x - 2.5, y: y + 1), to: CGPoint(x: x + 2.5, y: y + 1), dip: 0)
        case .unsure: arc(from: CGPoint(x: x - 3, y: y + 2), to: CGPoint(x: x + 3, y: y + 1.5), dip: -2)
        case .listening: arc(from: CGPoint(x: x - 2.5, y: y), to: CGPoint(x: x + 2.5, y: y), dip: 3)
        case .talking:
            let open = 1.8 + 2.4 * abs(sin(time * 6))
            context.fill(Path(ellipseIn: CGRect(x: x - 2.8, y: y, width: 5.6, height: open)), with: .color(line))
        }
    }

    private func arc(from start: CGPoint, to end: CGPoint, dip: Double) {
        stroke(Path { path in
            path.move(to: start)
            path.addQuadCurve(to: end, control: CGPoint(x: (start.x + end.x) / 2, y: (start.y + end.y) / 2 + dip))
        }, width: 2.1)
    }
}
