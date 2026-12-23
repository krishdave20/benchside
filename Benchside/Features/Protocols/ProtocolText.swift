import Foundation

/// Words for protocols and their steps.
struct ProtocolText {
    /// A number that belongs to a step, with the symbol drawn next to it.
    struct Fact: Hashable, Identifiable {
        var symbol: String
        var screen: String
        var spoken: String
        var id: String { symbol }
    }

    var quantities = QuantityText()

    func facts(_ step: ProtocolStep) -> [Fact] {
        [step.timer.map(timer), step.temperature.map(fact), step.speed.map(fact)].compactMap(\.self)
    }

    func timer(_ program: TimerProgram) -> Fact {
        if let waits = program.waits, !waits.isEmpty {
            let facts = waits.map(fact)
            return Fact(
                symbol: "timer", screen: facts.map(\.screen).joined(separator: Copy.text("protocol.wait.then")),
                spoken: facts.map(\.spoken).joined(separator: Copy.text("protocol.wait.then")))
        }
        let parts = counted("protocol.program", program.stages.reduce(0) { $0 + $1.steps.count })
        return Fact(symbol: "timer", screen: parts, spoken: parts)
    }

    func fact(_ time: TimeSpan) -> Fact { fact("timer", .time(time)) }
    /// "5 min", or "3 × 5 min".
    func fact(_ wait: StepWait) -> Fact {
        var fact = fact(wait.time)
        guard wait.count > 1 else { return fact }
        fact.screen = Copy.text("protocol.wait.times", String(wait.count), fact.screen)
        fact.spoken = Copy.text("protocol.wait.times.spoken", String(wait.count), fact.spoken)
        return fact
    }

    func fact(_ temperature: Temperature) -> Fact { fact("thermometer.medium", .temperature(temperature)) }
    func fact(_ speed: SpinSpeed) -> Fact {
        switch speed {
        case .rpm(let speed): fact("arrow.triangle.2.circlepath", .speed(speed))
        case .force(let force): fact("arrow.triangle.2.circlepath", .force(force))
        }
    }

    private func fact(_ symbol: String, _ value: RecordedValue) -> Fact {
        Fact(
            symbol: symbol, screen: quantities.screen(value, field: .elapsedTime),
            spoken: quantities.spoken(value, field: .elapsedTime))
    }

    /// One line for VoiceOver.
    func spoken(_ step: ProtocolStep, number: Int) -> String {
        ([Copy.text("protocol.step.number", String(number)), step.name] + facts(step).map(\.spoken) + [step.notes])
            .filter { !$0.isBlank }.joined(separator: ", ")
    }

    func material(_ material: Material, spoken: Bool = false) -> String {
        let field = Field.elapsedTime
        return [material.amount, material.concentration].compactMap(\.self)
            .map { spoken ? quantities.spoken($0, field: field) : quantities.screen($0, field: field) }
            .joined(separator: ", ")
    }

    func stepCount(_ count: Int) -> String {
        count == 0 ? Copy.text("protocol.steps.none") : counted("protocol.steps", count)
    }

    /// "9 steps, 4 timers, 2 calculations", so that people see it before they start.
    @MainActor func overview(_ steps: [ProtocolStep]) -> String {
        let helps = steps.map(StepHelps.of)
        let timers = helps.reduce(0) { $0 + $1.timerCount }
        let calculations = helps.reduce(0) { $0 + $1.calculations.count }
        return ([stepCount(steps.count)] + [("protocol.help.timers", timers), ("protocol.help.calculations", calculations)]
            .filter { $0.1 > 0 }.map { counted($0.0, $0.1) }).joined(separator: ", ")
    }

    func timedSteps(_ timed: Int, of all: Int) -> String {
        timed == 0 ? Copy.text("protocol.check.timed.none") : Copy.text("protocol.check.timed", String(timed), counted("protocol.steps", all))
    }

    func copyName(of name: String) -> (Int) -> String {
        { $0 == 1 ? Copy.text("protocol.copy.first", name) : Copy.text("protocol.copy.more", name, String($0)) }
    }

    func emptyPages(_ pages: [Int]) -> String {
        Copy.text("protocol.file.emptyPages.\(pages.count == 1 ? "one" : "other")", pages.map(String.init).joined(separator: ", "))
    }

    func notice(_ notice: ItemKeeper<SavedProtocol>.Notice) -> String {
        switch notice {
        case .notSaved: Copy.text("protocol.notice.notSaved")
        case .unreadable(let count): counted("protocol.notice.unreadable", count)
        }
    }

    func counted(_ key: String, _ count: Int) -> String {
        Copy.text("\(key).\(count == 1 ? "one" : "other")", String(count))
    }
}
