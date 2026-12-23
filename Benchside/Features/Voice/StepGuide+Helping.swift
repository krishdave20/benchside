import Foundation

/// What Erlen can do in the step: time it, or work something out.
extension StepGuide {
    /// The one thing that matters most in a step, with what a "yes" would do.
    struct Highlight {
        var screen: String
        var spoken: String
        var offer: Intent?

        init(_ screen: String, spoken: String? = nil, offer: Intent? = nil) {
            (self.screen, self.spoken, self.offer) = (screen, spoken ?? screen, offer)
        }
    }

    /// The wait first, then something to work out, then the temperature or the speed. Nil if there is nothing.
    func highlight(_ step: RunStep, in item: FollowedRun) -> Highlight? {
        guard !step.isSettled else { return nil }
        if let timer = timer(of: step, in: item) {
            return timer.phase(at: now()) == .running ? Highlight(Copy.text("steps.timer.running")) : nil
        }
        let text = words.protocols
        // The place already says how long a saved timer is.
        if step.step.timer != nil { return Highlight(Copy.text("steps.offerTimer"), offer: .command(.stepTimer)) }
        let help = StepHelps.of(step.step)
        if let time = help.onlyTime {
            let fact = text.timer(time)
            return Highlight(
                Copy.text("protocol.say.wait", fact.screen), spoken: Copy.text("protocol.say.wait", fact.spoken), offer: .startTimer(time))
        }
        if help.offers.count > 3 { return Highlight(Copy.text("protocol.say.waits.many", String(help.offers.count))) }
        // A range or two waits: the person says which, so nothing is picked for them.
        if !help.offers.isEmpty {
            let facts = help.offers.map(text.timer), or = Copy.text("protocol.say.or")
            return Highlight(
                Copy.text("protocol.say.waits", facts.map(\.screen).joined(separator: or)),
                spoken: Copy.text("protocol.say.waits", facts.map(\.spoken).joined(separator: or)))
        }
        if help.hasOpenTime { return Highlight(Copy.text("protocol.say.overnight"), offer: .command(.stepTimer)) }
        let open = help.calculations.filter { !isWorkedOut($0, on: step, in: item) }
        if let made = open.first(where: { $0.tool != .speed && $0.tool != .force }) { return offer(made) }
        if let fact = step.step.temperature.map(text.fact) ?? step.step.speed.map(text.fact) {
            return Highlight(fact.screen, spoken: fact.spoken)
        }
        return open.first.map(offer)
    }

    private func offer(_ made: StepCalculation) -> Highlight {
        Highlight(Copy.text("protocol.say.math", made.title), offer: .command(.workOut))
    }

    private func isWorkedOut(_ made: StepCalculation, on step: RunStep, in item: FollowedRun) -> Bool {
        item.workedOut?[step.id]?.contains { $0.record.kind == made.kind } == true
    }

    // MARK: Times from the text

    /// True if the step on screen has this time, or leaves it to the person.
    func knows(_ time: TimeSpan) -> Bool {
        guard let step = shown?.run.current, !step.isSettled else { return false }
        let help = StepHelps.of(step.step)
        return help.hasOpenTime || !choices(time, in: step.step, help).isEmpty
    }

    private func choices(_ time: TimeSpan, in step: ProtocolStep, _ help: StepHelp) -> [TimerProgram] {
        ([step.timer].compactMap(\.self) + help.offers).filter { program in
            program.singleTime == time || program.waits.map { !$0.isEmpty && $0.allSatisfy { $0.time == time } } == true
        }
    }

    /// A time that the step's words give, so that its timer belongs to the step. Nil for any other time.
    func startTimer(_ time: TimeSpan, named name: String?, in item: FollowedRun) -> Result? {
        guard let step = item.run.current, !step.isSettled,
            name == nil || name?.lowercased() == step.step.name.lowercased()
        else { return nil }
        let help = StepHelps.of(step.step)
        let choices = choices(time, in: step.step, help)
        if choices.count == 1 { return startTimer(item, choices[0]) }
        // "Overnight" leaves the time to the person, and this is it.
        return help.hasOpenTime && timer(of: step, in: item) == nil ? startTimer(item, .single(time)) : nil
    }

    // MARK: Working it out

    /// By voice where every number can be asked for, and otherwise on the page.
    func workOut(_ item: FollowedRun) -> Result {
        guard let step = item.run.current else { return .said(words.end) }
        let all = StepHelps.of(step.step).calculations
        guard let made = all.first(where: { !isWorkedOut($0, on: step, in: item) }) ?? all.first else {
            return .said(.init(Copy.text("protocol.say.math.none")))
        }
        guard made.canBeSaid else {
            calculating = made
            return .said(.init(Copy.text("protocol.say.math.open", made.title)))
        }
        let known = made.known.sorted { $0.key.rawValue < $1.key.rawValue }.map { RecordedItem($0.key, $0.value) }
        return .work(CalculationRequest(kind: made.kind, known: known))
    }

    /// Keeps a spoken answer with the step on screen, if it is one the step asks for.
    func keep(_ answer: LoggedCalculation) {
        guard let shown, let step = shown.run.current,
            StepHelps.of(step.step).calculations.contains(where: { $0.kind == answer.record.kind })
        else { return }
        desk.keep(answer, on: step.id, in: shown.id)
    }
}

extension StepCalculation {
    var kind: CalculationKind {
        switch tool {
        case .dilution: .dilution
        case .antibiotic: .workingConcentration
        case .molarity: .molarity
        case .percentWeight, .percentVolume: .percentSolution
        case .serialDilution: .serialDilution
        case .masterMix: .masterMix
        case .gel: .agaroseGel
        case .dnaConcentration, .protein: .absorbance
        case .digest: .digest
        case .ligation: .ligation
        case .transformation: .transformationEfficiency
        case .primer: .primerResuspension
        case .targetOpticalDensity: .cultureDensity
        case .growth: .growth
        case .colonies: .colonyCount
        case .cellCount: .hemocytometer
        case .split: .split
        case .seeding: .seeding
        case .speed, .force: .centrifuge
        }
    }

    /// The voice asks for one number at a time. An antibiotic needs its name, and a long form is quicker to see.
    var canBeSaid: Bool {
        switch tool {
        case .dilution, .molarity, .serialDilution, .gel, .primer, .targetOpticalDensity, .growth, .colonies, .split, .speed, .force: true
        default: false
        }
    }
}
