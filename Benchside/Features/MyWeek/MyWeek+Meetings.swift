import Foundation

extension MyWeek {
    private var today: CalendarDay { CalendarDay(now()) }

    /// Today's and later ones, soonest first.
    var comingMeetings: [LabMeeting] { meetingKeeper.items.filter { $0.day >= today }.sorted { $0.isBefore($1) } }
    /// Newest first.
    var pastMeetings: [LabMeeting] { meetingKeeper.items.filter { $0.day < today }.sorted { $1.isBefore($0) } }

    func meeting(_ id: LabMeeting.ID) -> LabMeeting? { meetingKeeper[id] }

    func put(_ meeting: LabMeeting) { meetingKeeper.put(meeting) }

    /// Saves only if something is different.
    func change(_ id: LabMeeting.ID, _ body: (inout LabMeeting) -> Void) {
        guard let old = meetingKeeper[id] else { return }
        var new = old
        body(&new)
        if new != old { meetingKeeper.put(new) }
    }

    func removeMeeting(_ meeting: LabMeeting) -> UndoOffer {
        meetingKeeper.remove(meeting.id)
        return UndoOffer(words: Copy.text("week.meeting.deleted")) { [self] in put(meeting) }
    }

    func removePoint(_ point: LabMeeting.Point, from id: LabMeeting.ID) -> UndoOffer {
        var index: Int?
        change(id) { index = $0.remove(point.id) }
        return UndoOffer(words: Copy.text("week.point.deleted")) { [self] in change(id) { $0.add(point, at: index) } }
    }

    /// A point typed by hand. What the person needs from their PI also goes on the list of questions,
    /// so its answer has somewhere to live.
    func write(_ words: String, in section: LabMeeting.Section, of id: LabMeeting.ID) {
        guard let words = words.nilIfBlank else { return }
        let source = section == .need ? addQuestion(words).map { question in
            LabMeeting.Source(entry: question, session: log.session(with: question)?.id)
        } : nil
        change(id) { $0.add(.init(section, words, source: source)) }
    }

    // MARK: From the record

    func gatheringStart(of meeting: LabMeeting) -> Date { meeting.gatheringStart(among: meetingKeeper.items, now: now()) }

    func material(for meeting: LabMeeting, runs: [FollowedRun]) -> MeetingMaterial {
        MeetingMaterial(
            sessions: sessions, notes: log.notes, runs: runs, since: gatheringStart(of: meeting), until: now(), mark: mark)
    }

    /// Fills an empty plan with everything the record has for it, to cut down from there. Undo takes away
    /// what it added and leaves whatever was written since.
    func startFromWeek(_ id: LabMeeting.ID, runs: [FollowedRun]) -> UndoOffer? {
        guard let meeting = meeting(id), meeting.points.isEmpty else { return nil }
        let text = MeetingText(week: MyWeekText(mentor: mentor))
        let points = material(for: meeting, runs: runs).items.map { LabMeeting.Point($0.section, text.words($0), source: $0.source) }
        guard !points.isEmpty else { return nil }
        change(id) { meeting in for point in points { meeting.add(point) } }
        return UndoOffer(words: text.week.sessions.count("week.pick.all.done", points.count)) { [self] in
            change(id) { meeting in for point in points { meeting.remove(point.id) } }
        }
    }

    /// Without the ones the person has put aside.
    func gaps(for meeting: LabMeeting, runs: [FollowedRun]) -> [RecordGap] {
        RecordGap.find(sessions: sessions, runs: runs, since: gatheringStart(of: meeting), until: now())
            .filter { !meeting.hiddenGaps.contains($0.id) }
    }

    /// The questions in this meeting's plan that are still in the notebook.
    func questions(in meeting: LabMeeting) -> [PIQuestion] {
        meeting.points(in: .need).compactMap { $0.source?.entry }.compactMap(question)
    }
}
