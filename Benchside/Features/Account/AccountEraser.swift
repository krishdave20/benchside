import Foundation

/// Deletes the account, and only on request other things too. No views, so tests can show exactly
/// what goes and what stays.
@MainActor struct AccountEraser {
    /// What can go along with the account. Nothing does unless it is picked.
    enum Extra: String, CaseIterable, Identifiable {
        case bottles, sessions, protocols, plans, sheets
        var id: Self { self }
    }

    let keeper: ProfileKeeper
    let shelf: ItemKeeper<Stock>
    let places: LocationBook
    let log: SessionLog
    let protocols: ItemKeeper<SavedProtocol>
    /// Answers and meetings go with the notes they are about.
    let week: MyWeek
    /// Turned off along with the account, so no tick or link to an event stays behind.
    let calendar: CalendarBook
    var topics: TopicBook?
    /// Kits and the like go with the bottles.
    var lab: LabThings?
    var desk: ProtocolDesk?
    var day: DayBook?
    var leaving: LeavingBook?
    var thaw: ThawBook?
    var reminders: ReminderBook?
    var sheets: Sheets?
    /// Which sessions got a stamp.
    var fun: Extras?
    /// Stops listening at once.
    var ear: SessionEar?
    var defaults = UserDefaults.standard

    /// What somebody filled in at the bench.
    struct Sheets {
        let pipettes: ItemKeeper<Pipette>
        let tubes: ItemKeeper<Tube>
        let mixes: ItemKeeper<MixSheet>
        let plates: ItemKeeper<PlateSheet>

        @MainActor var count: Int { pipettes.items.count + tubes.items.count + mixes.items.count + plates.items.count }

        @MainActor func eraseEverything() -> Bool {
            // A list first, so that all four are emptied even if one of the files refuses.
            let areGone = [pipettes.removeAll(), tubes.removeAll(), mixes.removeAll(), plates.removeAll()]
            return areGone.allSatisfy(\.self)
        }
    }

    /// How many things that would delete, so the question can say it.
    func count(_ extra: Extra) -> Int {
        switch extra {
        case .bottles: shelf.items.count + places.list.all.count + (lab?.count ?? 0)
        case .sessions: log.past.count + looseNotes.count
        case .protocols: protocols.items.count
        case .plans:
            (day?.plan.items.count ?? 0) + (day?.plan.tasks?.count ?? 0) + (leaving?.list.items.count ?? 0) + (thaw?.list.items.count ?? 0)
                + (reminders?.list.items.count ?? 0)
        case .sheets: sheets?.count ?? 0
        }
    }

    /// False if something picked could not be deleted from its file. The app then says so.
    func delete(alongWith extras: Set<Extra> = []) -> Bool {
        ear?.accountDeleted()
        keeper.deleteAccount()
        var isDone = calendar.turnOff()
        if extras.contains(.bottles) {
            for stock in shelf.items { shelf.remove(stock.id) }
            for place in places.list.all { places.remove(place.id) }
            isDone = (lab?.eraseEverything() ?? true) && shelf.notice != .notSaved && places.keeper.notice != .notSaved && isDone
        }
        if extras.contains(.sessions) {
            let notes = looseNotes
            for session in log.past { log.removeSession(session.id) }
            for note in notes { log.remove(note.id) }
            // Or the Notebook would offer to put the last one back.
            log.removed.map { log.forgetRemoved($0.id) }
            for topic in topics?.list.all ?? [] { topics?.remove(topic.id) }
            topics?.offer = nil
            fun?.forgetStamps()
            isDone = week.eraseEverything() && isDone && !log.isNotSaved && topics?.keeper.notice != .notSaved
        }
        if extras.contains(.protocols) {
            for item in protocols.items { protocols.remove(item.id) }
            // The finished ones have the steps in them too.
            for run in desk?.everyRun ?? [] where run.run.isEnded { desk?.remove(run.id) }
            isDone = isDone && protocols.notice != .notSaved && desk?.isNotSaved != true
        }
        if extras.contains(.plans) {
            day?.clear()
            leaving?.clear()
            thaw?.clear()
            reminders?.clear()
        }
        if extras.contains(.sheets) { isDone = (sheets?.eraseEverything() ?? true) && isDone }
        // Last, because emptying a list saves it once more.
        EraseRule.clear(Set([.always] + extras.map(EraseRule.with)), in: defaults)
        return isDone
    }

    /// Notes outside any session. Those in the running session stay with it.
    private var looseNotes: [LogEntry] {
        let inSessions = Set((log.past + [log.current].compactMap(\.self)).flatMap { $0.entries.map(\.id) })
        return log.notes.filter { !inSessions.contains($0.id) }
    }
}

/// Decides, once at launch, whether to open "Get to know Erlen".
enum OnboardingRule {
    /// Never over something that is going on. The next quiet launch asks instead. A timer that has
    /// run out counts too, because the person may have opened the app to stop it.
    static func opens(offersAccount: Bool, timers: Int, isInSession: Bool, protocolsUnderWay: Int) -> Bool {
        offersAccount && timers == 0 && !isInSession && protocolsUnderWay == 0
    }
}
