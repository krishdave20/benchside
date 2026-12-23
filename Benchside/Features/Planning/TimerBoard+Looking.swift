extension TimerBoard: TimerLooking {
    func timer(_ id: TimerRun.ID) -> TimerRun? { timers[id] }
}
