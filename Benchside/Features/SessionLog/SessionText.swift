import Foundation

/// Words for sessions and the entries in them.
struct SessionText {
    static let doneLines = 6
    var calculations = CalculationText()
    var timers = TimerText()

    // MARK: Sessions

    /// Whole minutes, once there is one. Nobody needs the seconds of a day at the bench.
    func duration(_ time: TimeSpan, spoken: Bool = false) -> String {
        let seconds = time.value(in: .seconds)
        let value = RecordedValue.time(TimeSpan(seconds < 60 ? seconds.rounded() : (seconds / 60).rounded(.down) * 60, .seconds))
        return spoken
            ? calculations.quantities.spoken(value, field: .elapsedTime)
            : calculations.quantities.screen(value, field: .elapsedTime)
    }

    func count(_ key: String, _ count: Int) -> String {
        Copy.text("\(key).\(count == 1 ? "one" : "other")", String(count))
    }

    /// "2 sessions, 1 run, 5 notes". With nothing else it says only the sessions, even if there are none.
    func contents(_ sessions: Int, runs: Int = 0, notes: Int) -> String {
        [
            sessions > 0 || runs + notes == 0 ? count("topic.sessions", sessions) : nil,
            runs > 0 ? count("topic.runs", runs) : nil, notes > 0 ? count("topic.notes", notes) : nil,
        ].compactMap(\.self).joined(separator: ", ")
    }

    /// What a session without a name was about: its protocols, or else what was worked out, measured,
    /// timed or written down in it, in that order. Nil if it does not say.
    func done(in session: Session) -> String? {
        func names(_ name: (LogEntry.Content) -> String?) -> [String] {
            session.entries.reduce(into: []) { names, entry in
                if let name = name(entry.content), !names.contains(name) { names.append(name) }
            }
        }
        let kinds: [() -> [String]] = [
            { session.protocolsRun.map(\.name) },
            { names { if case .calculation = $0 { title($0) } else { nil } } },
            { names { if case .reading = $0 { title($0) } else { nil } } },
            { names { if case .timer(let event) = $0, event.name != nil { title($0) } else { nil } } },
            // A brain dump is private, and too long to be a name.
            { names { if case .note(let note) = $0, !note.tags.contains(.dump) { note.text } else { nil } }.prefix(1).map(\.self) },
        ]
        guard let found = kinds.lazy.map({ $0() }).first(where: { !$0.isEmpty }) else { return nil }
        let few = found.prefix(2).joined(separator: ", ")
        return found.count > 2 ? Copy.text("session.done.more", few, String(found.count - 2)) : few
    }

    /// The time, with the day in front if it was not today.
    func moment(_ date: Date, now: Date = .now) -> String {
        Calendar.current.isDate(date, inSameDayAs: now)
            ? date.formatted(date: .omitted, time: .shortened)
            : date.formatted(.dateTime.weekday().day().month().hour().minute())
    }

    // MARK: Entries

    func symbol(_ content: LogEntry.Content) -> String {
        switch content {
        case .note: "pencil"
        case .calculation: "function"
        case .timer: "timer"
        case .step: "list.clipboard"
        case .reading: "number"
        }
    }

    func title(_ content: LogEntry.Content) -> String {
        switch content {
        case .note(let note): note.text
        case .calculation(let made): calculations.title(made.record.kind, reagent: made.reagent)
        case .timer(let event): timers.name(event.name)
        case .step(let event): event.step.step.name
        case .reading(let value): timers.name(value.label)
        }
    }

    func detail(_ content: LogEntry.Content, spoken: Bool = false) -> String? {
        switch content {
        case .note(let note):
            // In a fixed order. A set has none.
            let tags = Note.Tag.allCases.filter(note.tags.contains).map { Copy.text("note.tag.\($0.rawValue)") }
            return tags.isEmpty ? nil : tags.joined(separator: ", ")
        case .calculation(let made):
            guard let main = made.record.results.first else { return nil }
            if spoken { return calculations.spoken(main, reagent: made.reagent, precision: .result) }
            let value = calculations.quantities.screen(main.value, field: main.field, precision: .result)
            return "\(calculations.label(main, reagent: made.reagent)): \(value)"
        case .timer(let event):
            switch event.kind {
            case .started(let program):
                guard program.isSingle, let time = program.stages.first?.steps.first?.duration else {
                    return Copy.text("entry.timer.started")
                }
                return Copy.text("entry.timer.started.time", self.value(.time(time), spoken: spoken))
            case .finished: return Copy.text("entry.timer.finished")
            case .stopped: return Copy.text("entry.timer.stopped")
            }
        case .step(let event):
            let (key, reason): (String, String?) = switch event.step.outcome {
            case .pending: ("entry.step.pending", nil)
            case .done: ("entry.step.done", nil)
            case .skipped(let reason, _): ("entry.step.skipped", reason)
            case .stopped(let reason, _): ("entry.step.stopped", reason)
            }
            return [Copy.text(key, event.protocolName), reason].compactMap(\.self).joined(separator: " ")
        case .reading(let value):
            return self.value(value.value, spoken: spoken)
        }
    }

    private func value(_ value: RecordedValue, spoken: Bool) -> String {
        spoken
            ? calculations.quantities.spoken(value, field: .volume)
            : calculations.quantities.screen(value, field: .volume)
    }
}

private extension TimerProgram {
    var isSingle: Bool { stages.count == 1 && stages[0].repeats == 1 && stages[0].steps.count == 1 }
}
