import Foundation

/// Something the notes do not say, which someone in a meeting might ask about.
///
/// It is about the notes and never about the experiment. Only what the record shows for certain is
/// listed. Whenever there is doubt, nothing is said.
struct RecordGap: Identifiable, Hashable, Sendable {
    enum Kind: Hashable, Sendable {
        /// Something such as a gel was run, and no note from that session mentions a control.
        case noControl(of: String)
        /// A step was skipped, or stopped part way, and nobody wrote why.
        case noReason(step: String, wasSkipped: Bool)
        /// A session with things done in it and no note.
        case noNotes
        /// A protocol was closed with steps neither done nor skipped.
        case unmarkedSteps(Int, of: String)
    }

    let id: String
    let kind: Kind
    let source: LabMeeting.Source
    let at: Date

    /// Everything that is usually run next to a control.
    private static let runs = ["gel", "blot", "western", "pcr", "qpcr", "elisa"]
    /// The start of a word that could mean a control. One of these anywhere, and nothing is said.
    private static let controls = [
        "control", "kontrol", "ctrl", "ctl", "temoin", "blank", "mock", "sham", "vehicle", "placebo", "untreated", "uninduced",
        "uncut", "undigested", "empty", "scramble", "wt", "wild", "wildtype", "parental", "isotype", "neg", "pos", "ntc", "nrt",
        "nt", "reference", "standard", "baseline", "housekeeping", "loading", "ko", "knockout", "minus", "plus", "without",
    ]

    /// Oldest first.
    static func find(sessions: [Session], runs: [FollowedRun], since: Date, until: Date) -> [RecordGap] {
        func isNew(_ date: Date) -> Bool { since <= date && date <= until }
        var gaps: [RecordGap] = []
        // A session that is still going may yet get its notes.
        for session in sessions where session.isEnded && isNew(session.startedAt) && !session.entries.isEmpty {
            if !session.entries.contains(where: \.isNote) {
                gaps.append(RecordGap(
                    id: "notes.\(session.id)", kind: .noNotes, source: .init(session: session.id), at: session.startedAt))
            } else if let thing = uncontrolled(session, runs) {
                gaps.append(RecordGap(
                    id: "control.\(session.id)", kind: .noControl(of: thing), source: .init(session: session.id),
                    at: session.startedAt))
            }
            gaps += withoutReason(session, runs)
        }
        for item in runs {
            guard let ended = item.run.endedAt, isNew(ended) else { continue }
            let attempts = Dictionary(grouping: item.run.steps, by: \.step.id)
            let left = attempts.values.count { $0.allSatisfy { !$0.isSettled } }
            guard left > 0 else { continue }
            gaps.append(RecordGap(
                id: "steps.\(item.id)", kind: .unmarkedSteps(left, of: item.name), source: .init(run: item.id), at: ended))
        }
        return gaps.sorted { $0.at < $1.at }
    }

    /// What was run, if a step for it was marked done and nothing in the session reads like a control.
    /// A plan in a note, or a calculation, does not prove that anything was run.
    private static func uncontrolled(_ session: Session, _ runs: [FollowedRun]) -> String? {
        var thing: String?
        for case .step(let event) in session.entries.map(\.content) {
            guard case .done = event.step.outcome, thing == nil else { continue }
            thing = words(event.step.step.name).first(where: Self.runs.contains)
        }
        guard let thing else { return nil }
        let everything = session.entries.flatMap { texts($0.content) } + runs
            .filter { run in session.entries.contains { if case .step(let event) = $0.content { event.run == run.id } else { false } } }
            .flatMap(texts)
        // The words above are Latin letters. In another script a control would be missed.
        guard everything.allSatisfy({ $0.unicodeScalars.allSatisfy { !$0.properties.isAlphabetic || $0.value < 0x250 } }) else { return nil }
        let isMentioned = everything.contains { text in words(text).contains { word in controls.contains(where: word.hasPrefix) } }
        return isMentioned ? nil : thing
    }

    private static func withoutReason(_ session: Session, _ runs: [FollowedRun]) -> [RecordGap] {
        session.entries.compactMap { entry in
            guard case .step(let event) = entry.content else { return nil }
            let wasSkipped: Bool
            switch event.step.outcome {
            case .skipped(nil, _): wasSkipped = true
            case .stopped(nil, _): wasSkipped = false
            default: return nil
            }
            if let run = runs.first(where: { $0.id == event.run })?.run {
                // It may have been marked by mistake and done after all, or explained in a note.
                let isStillSo = run.steps.contains { $0.id == event.step.id && $0.outcome == event.step.outcome }
                guard isStillSo, !run.hasNotes else { return nil }
            }
            return RecordGap(
                id: "reason.\(entry.id)", kind: .noReason(step: event.step.step.name, wasSkipped: wasSkipped),
                source: .init(entry: entry.id, session: session.id), at: entry.at)
        }
    }

    // MARK: Words

    private static func texts(_ content: LogEntry.Content) -> [String] {
        switch content {
        case .note(let note): [note.text]
        case .calculation(let made):
            [made.reagent, made.bottle?.name].compactMap(\.self) + (made.record.inputs + made.record.results).compactMap(\.name)
        case .timer(let event): [event.name].compactMap(\.self)
        case .step(let event): [event.protocolName, event.step.step.name, event.step.step.notes]
        case .reading(let value): [value.label]
        }
    }

    private static func texts(_ item: FollowedRun) -> [String] {
        let run = item.run
        let notes = run.changes.compactMap { if case .noted(_, let text) = $0.kind { text } else { nil } }
        return [run.original.name, run.original.notes] + run.original.materials.flatMap { [$0.name, $0.notes] }
            + run.steps.flatMap { [$0.step.name, $0.step.notes] } + notes
    }

    private static func words(_ text: String) -> [String] {
        text.folding(options: [.caseInsensitive, .diacriticInsensitive], locale: nil).lowercased()
            .split { !$0.isLetter && !$0.isNumber }.map(String.init)
    }
}
