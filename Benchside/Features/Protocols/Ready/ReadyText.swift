import Foundation

/// Words for what to get ready. Each line repeats what the step says, or what the person wrote.
struct ReadyText {
    private let text = ProtocolText()

    func symbol(_ kind: Preparation.Kind) -> String {
        switch kind {
        case .ice: "snowflake"
        case .heat: "flame"
        case .chill: "thermometer.snowflake"
        case .thaw: "drop"
        case .warmUp: "sun.max"
        case .other: "checklist"
        }
    }

    func name(_ kind: Preparation.Kind) -> String { Copy.text("protocol.ready.kind.\(kind.rawValue)") }

    /// A few words for a small mark, such as "heat block, 42 °C".
    func mark(_ preparation: Preparation, _ step: ProtocolStep) -> ProtocolText.Fact {
        let what = preparation.own ?? preparation.thing ?? name(preparation.kind)
        let temperature = preparation.temperature(of: step).map(text.fact)
        return ProtocolText.Fact(
            symbol: symbol(preparation.kind), screen: [what, temperature?.screen].compactMap(\.self).joined(separator: ", "),
            spoken: [what, temperature?.spoken].compactMap(\.self).joined(separator: ", "))
    }

    /// "Step 6 needs the heat block at 42 °C."
    func line(_ preparation: Preparation, _ step: ProtocolStep, number: Int, spoken: Bool = false) -> String {
        let number = String(number)
        if let own = preparation.own { return Copy.text("protocol.ready.line.own", number, own.asSentence) }
        let temperature = preparation.temperature(of: step).map(text.fact).map { spoken ? $0.spoken : $0.screen }
        switch (preparation.kind, preparation.thing, temperature) {
        case (.ice, let thing, _): return Copy.text("protocol.ready.line.ice", number, thing ?? "ice")
        case (_, let thing?, let temperature?): return Copy.text("protocol.ready.line.thing.at", number, thing, temperature)
        case (_, let thing?, nil): return Copy.text("protocol.ready.line.thing", number, thing)
        case (_, nil, let temperature?) where preparation.quote == nil:
            return Copy.text("protocol.ready.line.at", number, temperature)
        case (_, nil, _): return Copy.text("protocol.ready.line.quote", number, (preparation.quote ?? step.name).asSentence)
        }
    }
}

/// What to know before a run: what the protocol lists, what to get ready, and how long it is.
struct BeforeStart {
    struct Line: Hashable, Identifiable {
        /// For ticking it off. A `ReadyAhead.id`, or the ID of a material.
        let id: String
        let symbol: String
        let screen: String
        let spoken: String
    }

    let materials: [Line]
    let ready: [Line]
    let times: [ProtocolText.Fact]

    /// `number` turns a place in `steps` into the number the person sees.
    @MainActor init(materials: [Material], steps: [ProtocolStep], number: (Int) -> Int = { $0 + 1 }) {
        let (text, words) = (ProtocolText(), ReadyText())
        self.materials = materials.map { material in
            func line(_ spoken: Bool) -> String {
                [material.name, text.material(material, spoken: spoken)].filter { !$0.isBlank }.joined(separator: ", ")
            }
            return Line(id: material.id.uuidString, symbol: "shippingbox", screen: line(false), spoken: line(true).asSentence)
        }
        ready = steps.readyAhead.map { ahead in
            func line(_ spoken: Bool) -> String { words.line(ahead.preparation, ahead.step, number: number(ahead.index), spoken: spoken) }
            return Line(id: ahead.id, symbol: words.symbol(ahead.preparation.kind), screen: line(false), spoken: line(true))
        }
        let sum = steps.times
        var times: [ProtocolText.Fact] = []
        if sum.known.baseValue > 0 {
            let clock = TimerClock.spoken(sum.known)
            let known = Copy.text("protocol.before.known", clock)
            times.append(.init(symbol: "timer", screen: known, spoken: known))
        }
        // With a total, every step it leaves out matters. Without one, only those with no time to be found.
        let hasTotal = !times.isEmpty
        let left = hasTotal ? sum.untimed.count : steps.count { !$0.isFullyTimed && StepHelps.of($0).timerCount == 0 }
        if left > 0 {
            let untimed = text.counted(hasTotal ? "protocol.before.outside" : "protocol.before.untimed", left)
            times.append(.init(symbol: "questionmark.circle", screen: untimed, spoken: untimed))
        }
        self.times = times
    }

    @MainActor init(_ run: ProtocolRun) {
        let steps = run.steps.filter { !$0.isSettled }
        self.init(materials: run.original.materials, steps: steps.map(\.step)) { run.number(of: steps[$0]) }
    }

    /// To read out one at a time, waiting after each.
    var spokenLines: [String] { (materials + ready).map(\.spoken) + times.map(\.spoken) }
}

extension String {
    /// With a full stop, unless it ends in something like one.
    var asSentence: String { last.map { ".!?".contains($0) } ?? true ? self : self + "." }
}
