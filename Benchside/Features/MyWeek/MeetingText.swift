import Foundation

/// Words for a meeting. Everything about an experiment is either the person's own words or a fact
/// from the record.
struct MeetingText {
    var week = MyWeekText()

    // MARK: What was done

    func words(_ item: MeetingMaterial.Item) -> String {
        switch item.what {
        case .entry(let entry): words(entry)
        case .run(let followed) where followed.run.isEnded:
            Copy.text("week.item.run.done", day(item.at), followed.name, RunText().tally(followed.run.tally).joined(separator: ", "))
        case .run(let followed): Copy.text("week.item.run", followed.name, RunText().place(followed.run))
        case .session(let session): words(session)
        }
    }

    private func words(_ entry: LogEntry) -> String {
        let title = week.sessions.title(entry.content)
        guard !entry.isNote, let detail = week.sessions.detail(entry.content) else { return title }
        return "\(title): \(detail)"
    }

    /// The day, its name, and what was followed or worked out in it.
    private func words(_ session: Session) -> String {
        var done: [String] = []
        for entry in session.entries {
            let name: String? = switch entry.content {
            case .step(let event): event.protocolName
            case .calculation: week.sessions.title(entry.content)
            case .timer(let event): if case .started = event.kind { Copy.text("week.item.timer", week.sessions.title(entry.content)) } else { nil }
            case .note, .reading: nil
            }
            if let name, !done.contains(name) { done.append(name) }
        }
        let day = day(session.startedAt)
        let name = session.title.map { "\($0) (\(day))" } ?? day
        return done.isEmpty ? name : "\(name): \(done.joined(separator: ", "))"
    }

    func day(_ date: Date) -> String { date.formatted(.dateTime.weekday().day().month()) }

    // MARK: Gaps

    /// Says what the notes leave out, never what somebody did or did not do.
    func words(_ gap: RecordGap, in session: Session?) -> String {
        let place = session.map { session in session.title.map { "\($0) (\(day(session.startedAt)))" } ?? day(session.startedAt) } ?? day(gap.at)
        return switch gap.kind {
        case .noControl(let thing): Copy.text("week.gap.control", place, Self.asWritten(thing))
        case .noNotes: Copy.text("week.gap.notes", place)
        case .noReason(let step, let wasSkipped): Copy.text(wasSkipped ? "week.gap.skipped" : "week.gap.stopped", step, place)
        case .unmarkedSteps(let count, let name):
            Copy.text("week.gap.steps.\(count == 1 ? "one" : "other")", name, place, String(count))
        }
    }

    /// The record is searched in lower case, but nobody writes "pcr".
    private static func asWritten(_ thing: String) -> String {
        ["pcr": "PCR", "qpcr": "qPCR", "elisa": "ELISA"][thing] ?? thing
    }

    // MARK: To share

    func paper(_ meeting: LabMeeting) -> Paper {
        Paper(
            title: Copy.text("week.meeting.kind.\(meeting.kind.rawValue)"), subtitle: week.when(meeting),
            parts: meeting.sections.compactMap { section in
                let points = meeting.points(in: section)
                guard !points.isEmpty else { return nil }
                return Paper.Part(heading: week.section(section), lines: points.map(\.words), isList: true)
            })
    }
}

extension MyWeekText {
    /// "Thu 7 Jan, 14:00"
    func when(_ meeting: LabMeeting) -> String {
        let day = meeting.day.date().formatted(.dateTime.weekday().day().month())
        guard let start = meeting.start() else { return day }
        return "\(day), \(start.formatted(date: .omitted, time: .shortened))"
    }

    func section(_ section: LabMeeting.Section) -> String {
        section == .need ? Copy.text("week.section.need", mentorName) : Copy.text("week.section.\(section.rawValue)")
    }
}
