/// What the app can do in a step, from the step's own words.
struct StepHelp: Hashable, Sendable {
    /// Each time in the words that the saved timer does not cover, in the order of the text.
    let times: [FoundTime]
    /// The timers to start from them, each one once.
    let offers: [TimerProgram]
    let calculations: [StepCalculation]
    private let hasSavedTimer: Bool

    init(_ step: ProtocolStep) {
        let offers = StepWaits.offers(for: step)
        self.offers = offers
        times = StepWaits.find(in: step).reduce(into: []) { times, time in
            guard time.isOpen || time.choices.contains(where: offers.contains) else { return }
            if !times.contains(where: { $0.choices == time.choices && $0.isOpen == time.isOpen }) { times.append(time) }
        }
        calculations = StepCalculations.find(in: step)
        hasSavedTimer = step.timer != nil
    }

    /// "Overnight": the person types the time in.
    var hasOpenTime: Bool { times.contains(where: \.isOpen) }
    /// The one clear time in a step without a timer of its own.
    var onlyTime: TimerProgram? { !hasSavedTimer && !hasOpenTime && times.count == 1 && offers.count == 1 ? offers[0] : nil }
    /// A range counts as one, since one of its ends is started.
    var timerCount: Int { times.count + (hasSavedTimer ? 1 : 0) }
}
