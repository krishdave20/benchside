import Foundation

/// The ways from other screens to a run.
extension ProtocolDesk {
    /// This app's own choice. A culture can take a week, and after that a run is still in Protocols.
    static let fresh: TimeInterval = 7 * 24 * 3600

    /// The runs to go straight back to, the one touched last first.
    func leftOff(now: Date = .now) -> [FollowedRun] {
        underWay.filter { now.timeIntervalSince($0.lastActivity) < Self.fresh }.sorted { $0.lastActivity > $1.lastActivity }
    }

    /// The run a timer was started for, while that run is still going, and the step it is for.
    func step(with timer: TimerRun.ID) -> (item: FollowedRun, step: RunStep)? {
        for item in underWay {
            if let step = item.run.steps.first(where: { item.timers[$0.id] == timer }) { return (item, step) }
        }
        return nil
    }

    /// The runs with a page of their own in the Notebook. The others are in a session.
    func outside(_ log: SessionLog) -> [FollowedRun] { everyRun.outside(log.all) }
}

extension RunText {
    /// "Example. Step 2 of 6: Spin".
    func whereItIs(_ item: FollowedRun) -> String {
        guard let step = item.run.current else { return Copy.text("held.run.end", item.name, place(item.run)) }
        return Copy.text("held.run", item.name, place(item.run), step.step.name)
    }

    /// "Example, step 2 of 6": which step a timer is for.
    func leads(to step: RunStep, of item: FollowedRun) -> String {
        Copy.text("timers.step", item.name, String(item.run.number(of: step)), String(item.run.stepCount))
    }
}
