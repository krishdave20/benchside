import SwiftUI

/// How many places and how many tubes, and a drawing of where they go.
struct RotorView: View {
    /// The rotor stays the same from day to day. The number of tubes does not, so it is never kept.
    @AppStorage("rotorPlaces") private var places = ""
    @State private var tubes: String
    @State private var kept = NotebookMark()
    @State private var line = Int.random(in: 1...2)
    @FocusState private var focus: Field?

    init(tubes: String = "") { _tubes = State(initialValue: tubes) }

    enum Outcome: Equatable {
        case incomplete
        case unreadable(Field)
        case refused(RotorPlan.Problem)
        case done(RotorPlan)
    }

    static func outcome(places: String, tubes: String, locale: Locale = .autoupdatingCurrent) -> Outcome {
        guard !places.isBlank, !tubes.isBlank else { return .incomplete }
        guard let size = NumberEntry.count(places, locale: locale) else { return .unreadable(.rotorPlaces) }
        guard let count = NumberEntry.count(tubes, locale: locale) else { return .unreadable(.tubes) }
        do {
            return .done(try RotorPlan(places: size, tubes: count))
        } catch {
            return .refused(error as? RotorPlan.Problem ?? .noLayout)
        }
    }

    var body: some View {
        let outcome = Self.outcome(places: places, tubes: tubes)
        ScrollView {
            VStack(alignment: .leading, spacing: 20) {
                VStack(alignment: .leading, spacing: 16) {
                    field(.rotorPlaces, $places)
                    field(.tubes, $tubes)
                }
                .sketchCard()
                answer(outcome)
                Text(Copy.text("rotor.manual")).font(.callout)
            }
            .padding(20)
        }
        .scrollDismissesKeyboard(.interactively)
        .background { PageBackground() }
        .foregroundStyle(Look.ink)
        .navigationTitle(Copy.text("rotor.title"))
        .navigationBarTitleDisplayMode(.inline)
        .toolbar {
            // The number pad has no return button.
            ToolbarItemGroup(placement: .keyboard) {
                Spacer()
                if focus == .rotorPlaces { Button(Copy.text("calc.next")) { focus = .tubes } }
                Button(Copy.text("calc.done")) { focus = nil }.fontWeight(.bold)
            }
        }
        .recordsAnswer(logged(outcome), isTyping: focus != nil, kept: $kept)
    }

    private func logged(_ outcome: Outcome) -> LoggedCalculation? {
        if case .done(let plan) = outcome { LoggedCalculation(plan.record) } else { nil }
    }

    private func field(_ field: Field, _ typed: Binding<String>) -> some View {
        let name = CalculationText().name(field)
        return VStack(alignment: .leading, spacing: 6) {
            Text(name).font(.headline).accessibilityHidden(true)
            TextField("", text: typed)
                .font(Look.number(.title3))
                .monospacedDigit()
                .keyboardType(.numberPad)
                .focused($focus, equals: field)
                .inkField(isFocused: focus == field)
                .accessibilityLabel(name)
        }
    }

    // MARK: The answer

    @ViewBuilder private func answer(_ outcome: Outcome) -> some View {
        switch outcome {
        case .incomplete:
            HStack(spacing: 14) {
                Labware(kind: .tube, mood: .calm).frame(width: 64, height: 84)
                Text(Copy.text("rotor.waiting.\(line)")).font(Look.title(.headline))
            }
            .accessibilityElement(children: .combine)
        case .unreadable(let field): problem(Copy.text("calc.unreadable", CalculationText().name(field)))
        case .refused(let reason): problem(Self.words(reason))
        case .done(let plan):
            VStack(alignment: .leading, spacing: 18) {
                Text(Self.words(plan)).font(Look.title(.title3))
                RotorDrawing(plan: plan).frame(maxWidth: 380).frame(maxWidth: .infinity)
                places("rotor.tubes", plan.tubePlaces)
                if !plan.isBalancedAlone { places("rotor.balance", plan.balancePlaces) }
                Text(Copy.text("rotor.mass")).font(.callout)
            }
            .sketchCard()
            KeepLine(answer: LoggedCalculation(plan.record), kept: $kept)
        }
    }

    static func words(_ plan: RotorPlan) -> String {
        switch plan.balancePlaces.count {
        case 0: Copy.text("rotor.balanced")
        case 1: Copy.text("rotor.add.one", String(plan.tubes))
        default: Copy.text("rotor.add.other", String(plan.tubes), String(plan.balancePlaces.count))
        }
    }

    static func words(_ problem: RotorPlan.Problem) -> String {
        switch problem {
        case .places(let sizes): Copy.text("rotor.problem.places", String(sizes.lowerBound), String(sizes.upperBound))
        case .noTubes: Copy.text("rotor.problem.noTubes")
        case .tooMany(let places): Copy.text("rotor.problem.tooMany", String(places))
        case .noLayout: Copy.text("rotor.problem.noLayout")
        }
    }

    private func places(_ key: String, _ numbers: [Int]) -> some View {
        VStack(alignment: .leading, spacing: 2) {
            Text(Copy.text(key)).font(.subheadline)
            Text(numbers.map(String.init).joined(separator: ", ")).font(Look.number(.title2)).monospacedDigit()
        }
        .accessibilityElement(children: .combine)
    }

    private func problem(_ words: String) -> some View {
        Label(words, systemImage: "exclamationmark.triangle.fill")
            .font(.title3.weight(.semibold))
            .symbolRenderingMode(.multicolor)
            .sketchCard()
    }
}

/// The rotor from above. A tube is a filled circle, a balance tube a dashed one with a B, and an empty
/// place a thin ring. Every place has its number.
struct RotorDrawing: View {
    let plan: RotorPlan

    var body: some View {
        let tubes = Set(plan.tubePlaces)
        let balance = Set(plan.balancePlaces)
        Canvas { context, size in
            let middle = CGPoint(x: size.width / 2, y: size.height / 2)
            let edge = min(size.width, size.height) / 2 - 3
            // Neighbors must not touch, and a rotor with few places needs no giant tubes.
            let hole = min(edge * 0.17, .pi * edge * 0.76 / CGFloat(plan.places) * 0.88)
            let ring = edge - hole - 6
            func circle(_ center: CGPoint, _ radius: CGFloat) -> Path {
                Path(ellipseIn: CGRect(x: center.x - radius, y: center.y - radius, width: radius * 2, height: radius * 2))
            }
            context.fill(circle(middle, edge), with: .color(Look.page))
            context.stroke(circle(middle, edge), with: .color(Look.ink), lineWidth: Look.line)
            context.stroke(circle(middle, edge * 0.1), with: .color(Look.ink), lineWidth: Look.line)
            for place in 1...plan.places {
                // Place 1 is at the top, and they go round clockwise.
                let angle = 2 * Double.pi * Double(place - 1) / Double(plan.places) - .pi / 2
                func point(_ distance: CGFloat) -> CGPoint {
                    CGPoint(x: middle.x + distance * cos(angle), y: middle.y + distance * sin(angle))
                }
                let spot = circle(point(ring), hole)
                if tubes.contains(place) {
                    context.fill(spot, with: .color(Look.liquid))
                    context.stroke(spot, with: .color(Look.ink), lineWidth: Look.line)
                } else if balance.contains(place) {
                    context.fill(spot, with: .color(Look.highlighter))
                    context.stroke(spot, with: .color(Look.ink), style: StrokeStyle(lineWidth: Look.line, dash: [4, 3]))
                    context.draw(label("B", hole * 1.1), at: point(ring))
                } else {
                    context.stroke(spot, with: .color(Look.ink.opacity(0.4)), lineWidth: 1.5)
                }
                context.draw(label(String(place), max(9, min(hole * 0.8, 17))), at: point(ring - hole - max(11, hole * 0.65)))
            }
        }
        .aspectRatio(1, contentMode: .fit)
        // The places are listed in words underneath.
        .accessibilityHidden(true)
    }

    private func label(_ words: String, _ size: CGFloat) -> Text {
        Text(words).font(.system(size: size, weight: .bold, design: .rounded)).foregroundStyle(Look.ink)
    }
}
