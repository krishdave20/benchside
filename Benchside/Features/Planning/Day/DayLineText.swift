import Foundation

/// The words of one line of the day, for the screen and for a voice.
@MainActor struct DayLineText {
    let look: DayBook.Look
    private let plan = PlanText()
    private let timers = TimerText()

    init(_ look: DayBook.Look) { self.look = look }

    func title(_ line: DayLine) -> String {
        switch line.kind {
        case .work(let id, _), .wait(let id, _), .task(let id): look.name(id)
        case .meeting(let id): look.day.meetings.first { $0.id == id }?.title.nilIfBlank ?? Copy.text("calendar.untitled")
        case .lunch: Copy.text("plan.lunch")
        case .prep: Copy.text("protocol.ready.title")
        case .thaw: Copy.text("day.thaw")
        case .reminder(let id): look.reminders.first { $0.reminder == id }?.words ?? ""
        case .timer(let id): timers.name(look.timers.first { $0.id == id }?.name)
        case .leave: Copy.text("day.leave")
        }
    }

    func detail(_ line: DayLine) -> String? {
        switch line.kind {
        // A task goes by its own words, and a protocol says what there is to do.
        case .work(_, let placed): placed.map(\.block.name).joined(separator: ", ")
        case .wait(_, let placed): Copy.text("day.wait", placed.block.name)
        case .prep(let needs): needs.map { ready($0) }.joined(separator: "\n")
        case .thaw(let id): Copy.text("break.step", (look.thaws[id] ?? []).formatted(.list(type: .and)), look.name(id))
        case .reminder: Copy.text("day.reminder")
        case .timer: Copy.text("day.timer")
        case .task, .meeting, .lunch, .leave: nil
        }
    }

    private func ready(_ need: PrepPlanner.Need) -> String {
        "\(look.name(need.job)): \(ReadyText().line(need.ahead.preparation, need.ahead.step, number: need.number))"
    }

    // MARK: Times

    /// "2:00 PM", or "2:00 PM or later" behind a wait without a time.
    func start(_ line: DayLine) -> String {
        let time = plan.time(look.day.date(line.start), on: look.day.start)
        return line.isOpen ? Copy.text("day.open", time) : time
    }

    /// Nil for something that takes no time, or whose time is not set.
    func length(_ line: DayLine, spoken: Bool = false) -> String? {
        guard line.end > line.start else { return nil }
        let time = time(line.end - line.start, spoken: spoken)
        return line.isAbout && hasEstimate(line) ? Copy.text("day.about", time) : time
    }

    private func hasEstimate(_ line: DayLine) -> Bool {
        switch line.kind {
        case .work(_, let placed): placed.contains(where: \.block.isAbout)
        case .wait(_, let placed): placed.block.isAbout
        default: true
        }
    }

    /// "20 min" or "1 h 20 min".
    func time(_ seconds: Int, spoken: Bool = false) -> String {
        let minutes = (seconds + 59) / 60
        guard minutes >= 60 else { return spoken ? plan.spokenMinutes(seconds) : plan.minutes(seconds) }
        let hours = ProtocolText().counted("day.hours", minutes / 60)
        let rest = minutes % 60 * 60
        if spoken { return rest == 0 ? hours : "\(hours) \(plan.spokenMinutes(rest))" }
        let short = Copy.text("day.hours", String(minutes / 60))
        return rest == 0 ? short : "\(short) \(plan.minutes(rest))"
    }

    /// Everything about the line, for VoiceOver.
    func spoken(_ line: DayLine) -> String {
        [
            start(line), title(line), detail(line), length(line, spoken: true), line.isUnset ? Copy.text("day.unset") : nil,
            line.during == nil ? nil : Copy.text("day.during"),
        ].compactMap(\.self).joined(separator: ", ")
    }

    // MARK: What is odd about it

    func problems(_ line: DayLine) -> [String] {
        switch line.kind {
        case .work(let id, let placed):
            let over = placed.first?.overrun ?? 0
            return (over > 0 ? [Copy.text("plan.overrun", plan.minutes(over))] : []) + past(id, line)
        case .meeting(let id):
            guard let meeting = look.day.meetings.first(where: { $0.id == id }) else { return [] }
            return look.day.clashes(with: meeting).map { clash in
                let key = switch clash.kind {
                case .handsOn: "calendar.clash.hands"
                case .waitEnds: "calendar.clash.ends"
                case .begins: "calendar.clash.begins"
                }
                return Copy.text(key, look.name(clash.job), clash.step)
            }
        default: return []
        }
    }

    /// Only one under way can keep somebody longer than they want to stay.
    private func past(_ id: UUID, _ line: DayLine) -> [String] {
        guard let leave = look.lines.first(where: { $0.kind == .leave }), line.end > leave.start else { return [] }
        return [Copy.text("day.past", plan.time(look.day.date(line.end), on: look.day.start))]
    }

    // MARK: What was added

    /// "Protocol, at 2:00 PM" or "Task, about 15 min, after PCR".
    func understood(_ item: DayBook.Added, plan saved: DayPlan, spoken: Bool = false) -> String {
        let task = saved.tasks?.first { $0.id == item.id }
        let kind = task == nil ? "day.added.protocol" : task?.isToDo == true ? "day.added.toDo" : "day.added.task"
        let when = saved.when(item.id)
        var parts = [Copy.text(kind)]
        if let task { parts.append(task.minutes == nil ? Copy.text("day.about", time(task.seconds, spoken: spoken)) : time(task.seconds, spoken: spoken)) }
        if when?.day != nil { parts.append(Copy.text("day.tomorrow.small")) }
        if let time = when?.notBefore { parts.append(Copy.text("day.at", time.formatted(date: .omitted, time: .shortened))) }
        if let after = when?.after, let name = look.day.name(after) { parts.append(Copy.text("day.after", name)) }
        return parts.joined(separator: ", ")
    }

    func doubts(_ entry: DayEntry, spoken: Bool = false) -> [String] {
        entry.doubts.map { doubt in
            switch doubt {
            case .over(let minute): Copy.text("day.added.over", clock(minute))
            case .lengthUnused(let minutes): Copy.text("day.added.length", time(minutes * 60, spoken: spoken))
            }
        }
    }

    private func clock(_ minute: Int) -> String {
        Calendar.current.date(bySettingHour: minute / 60, minute: minute % 60, second: 0, of: look.day.start)?
            .formatted(date: .omitted, time: .shortened) ?? ""
    }
}
