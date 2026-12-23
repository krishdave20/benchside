import SwiftUI

/// Silly on purpose. An excuse is gone when the next one comes, and nothing saves it.
struct ExcusePage: View {
    @State private var excuse: Excuse = {
        var random = SystemRandomNumberGenerator()
        return .new(after: nil, using: &random)
    }()

    var body: some View {
        SettingsScroll(title: "fun.excuses") {
            VStack(spacing: 14) {
                SpeechBubble(words: words)
                Labware(kind: .flask, mood: .unsure).frame(height: 130).hops(on: excuse)
            }
            .frame(maxWidth: .infinity)
            Button(Copy.text("fun.excuses.new")) {
                var random = SystemRandomNumberGenerator()
                excuse = .new(after: excuse, using: &random)
                LittleSounds.pop.play()
                AccessibilityNotification.Announcement(words).post()
            }
            .buttonStyle(InkButtonStyle(isProminent: true))
            .frame(maxWidth: .infinity)
            Text(Copy.text("fun.excuses.note")).font(.subheadline).foregroundStyle(Look.faintInk)
                .multilineTextAlignment(.center).frame(maxWidth: .infinity)
        }
    }

    private var words: String {
        [("who", excuse.who), ("did", excuse.did), ("why", excuse.why)]
            .map { Copy.text("fun.excuse.\($0.0).\($0.1)") }.joined(separator: " ")
    }
}

/// Pipette tips. No money goes anywhere, and there is nothing to buy.
struct TipJarPage: View {
    private var extras: Extras { .shared }

    var body: some View {
        SettingsScroll(title: "fun.tips") {
            VStack(spacing: 18) {
                TipJar(count: extras.tips).frame(height: 220).hops(on: extras.tips)
                Text(Copy.text("fun.tips.count", String(extras.tips))).font(Look.title(.title2)).monospacedDigit()
                Button(Copy.text("fun.tips.drop")) {
                    extras.dropTip()
                    LittleSounds.plink.play()
                }
                .buttonStyle(InkButtonStyle(isProminent: true))
                if extras.tips > 0 { Button(Copy.text("fun.tips.empty")) { extras.emptyTips() }.buttonStyle(InkButtonStyle()) }
                Text(Copy.text("fun.tips.note")).foregroundStyle(Look.faintInk).multilineTextAlignment(.center)
            }
            .frame(maxWidth: .infinity)
        }
        .buzzes(.impact(weight: .light), trigger: extras.tips)
    }
}

/// A jar that fills up with tips. It is full at sixty, and the count goes on.
private struct TipJar: View {
    let count: Int

    var body: some View {
        Canvas { context, size in
            let scale = min(size.width / 100, size.height / 120)
            context.translateBy(x: (size.width - 100 * scale) / 2, y: 0)
            context.scaleBy(x: scale, y: scale)
            let pen = StrokeStyle(lineWidth: 3, lineCap: .round, lineJoin: .round)
            let jar = SketchBox(corner: 14).path(in: CGRect(x: 12, y: 22, width: 76, height: 94))
            context.fill(jar, with: .color(Look.card))
            for index in 0..<min(count, 60) {
                // Ten to a row. The lean depends on the place, so the pile looks thrown in but never moves.
                let (row, column) = (index / 10, index % 10)
                var tip = context
                tip.translateBy(x: 20 + Double(column) * 6.7, y: 104 - Double(row) * 12)
                tip.rotate(by: .degrees(Double((index * 37) % 50 - 25)))
                let shape = Path { path in
                    path.addLines([CGPoint(x: -2.6, y: -7), CGPoint(x: 2.6, y: -7), CGPoint(x: 0.7, y: 7), CGPoint(x: -0.7, y: 7)])
                    path.closeSubpath()
                }
                tip.fill(shape, with: .color(index.isMultiple(of: 3) ? Look.liquid : Look.agar))
                tip.stroke(shape, with: .color(Look.ink), lineWidth: 1)
            }
            context.stroke(jar, with: .color(Look.ink), style: pen)
            let lid = Path(roundedRect: CGRect(x: 8, y: 12, width: 84, height: 12), cornerRadius: 5)
            context.fill(lid, with: .color(Look.card))
            context.stroke(lid, with: .color(Look.ink), style: pen)
        }
        .accessibilityHidden(true)
    }
}

/// A goodbye for an experiment that did not make it. It is kind and short. Only the line on what was
/// learned can be kept, as an ordinary note, and only if somebody taps Save.
struct SendOffPage: View {
    @State private var name = ""
    @State private var learned = ""
    @State private var line: Int?
    @State private var isKept = false
    @FocusState private var focus: Field?
    @Environment(SessionLog.self) private var log
    @Environment(\.staysStill) private var staysStill

    private enum Field { case name, learned }

    var body: some View {
        SettingsScroll(title: "fun.sendOff") {
            if let line { goodbye(line) } else { ask }
        }
        .scrollDismissesKeyboard(.interactively)
    }

    @ViewBuilder private var ask: some View {
        VStack(alignment: .leading, spacing: 8) {
            Text(Copy.text("fun.sendOff.ask")).font(Look.title(.title3))
            TextField(Copy.text("fun.sendOff.ask"), text: $name, prompt: Text(Copy.text("account.optional")).foregroundStyle(Look.faintInk))
                .focused($focus, equals: .name)
                .inkField(isFocused: focus == .name)
        }
        Button(Copy.text("fun.sendOff.go")) {
            focus = nil
            withAnimation(staysStill ? nil : .easeInOut(duration: 0.6)) { line = .random(in: 1...3) }
        }
        .buttonStyle(InkButtonStyle(isProminent: true))
    }

    @ViewBuilder private func goodbye(_ line: Int) -> some View {
        VStack(spacing: 18) {
            Labware(kind: .tube, mood: .asleep).frame(height: 150)
            Text(name.nilIfBlank.map { Copy.text("fun.sendOff.named", $0) } ?? Copy.text("fun.sendOff.unnamed"))
                .font(Look.title(.title2))
            Text(Copy.text("fun.sendOff.line.\(line)")).font(.system(.title3, design: .serif))
        }
        .multilineTextAlignment(.center)
        .frame(maxWidth: .infinity)
        VStack(alignment: .leading, spacing: 12) {
            Text(Copy.text("fun.sendOff.learned")).font(Look.title(.title3))
            if isKept {
                Text(learned)
                Text(Copy.text("fun.sendOff.saved")).foregroundStyle(Look.faintInk)
            } else {
                TextField(Copy.text("fun.sendOff.learned"), text: $learned, prompt: Text(Copy.text("account.optional")).foregroundStyle(Look.faintInk), axis: .vertical)
                    .focused($focus, equals: .learned)
                    .inkField(isFocused: focus == .learned)
                Button(Copy.text("fun.sendOff.save")) {
                    focus = nil
                    isKept = log.addNote(learned)
                }
                .buttonStyle(InkButtonStyle())
                .disabled(learned.nilIfBlank == nil)
            }
        }
    }
}
