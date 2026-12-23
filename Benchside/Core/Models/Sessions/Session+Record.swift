import Foundation

/// A protocol as a session's steps name it.
struct ProtocolMark: Hashable, Sendable {
    /// Nil for steps saved before the id was written down.
    let id: UUID?
    let name: String
}

/// What the record itself says a session was about. Nothing here is saved a second time.
extension Session {
    /// Each protocol once, in the order they came up, under the name it had last.
    var protocolsRun: [ProtocolMark] {
        entries.reduce(into: []) { marks, entry in
            guard case .step(let event) = entry.content else { return }
            let mark = ProtocolMark(id: event.protocolID, name: event.protocolName)
            if let index = marks.firstIndex(where: { $0.id == mark.id && (mark.id != nil || $0.name == mark.name) }) {
                marks[index] = mark
            } else {
                marks.append(mark)
            }
        }
    }

    /// What was picked for the runs in this session. The last step of each run knows best, because a
    /// pick can be changed on the way.
    var runBottles: [UsedBottle] { runs.flatMap(runBottles) }

    func runBottles(of run: ProtocolRun.ID) -> [UsedBottle] {
        entries.reduce([]) { found, entry in
            if case .step(let event) = entry.content, event.run == run { event.bottles ?? [] } else { found }
        }
    }

    /// Each saved bottle that a calculation or a run used, as it was named that day.
    var bottlesUsed: [LoggedCalculation.Bottle] {
        let picked = runBottles.reduce(into: [LoggedCalculation.Bottle]()) { bottles, used in
            if !bottles.contains(where: { $0.id == used.bottle }) { bottles.append(.init(id: used.bottle, name: used.name)) }
        }
        return entries.reduce(into: picked) { bottles, entry in
            guard case .calculation(let made) = entry.content, let bottle = made.bottle,
                !bottles.contains(where: { $0.id == bottle.id }) else { return }
            bottles.append(bottle)
        }
    }

    /// Words to find it by. Its notes are left out, because search finds those by themselves.
    var searchTexts: [String] {
        [title].compactMap(\.self) + entries.flatMap { entry -> [String] in
            let labels = entry.values.searchTexts
            switch entry.content {
            case .note: return []
            case .calculation(let made):
                return labels + [made.reagent, made.bottle?.name, made.record.kind.rawValue].compactMap(\.self)
            case .timer(let event): return labels + [event.name].compactMap(\.self)
            case .step(let event): return labels + [event.protocolName, event.step.step.name]
            case .reading: return labels
            }
        }
    }
}

extension [LoggedValue] {
    /// What each value is called, and what it says if it is words, such as the name of a plate.
    var searchTexts: [String] {
        flatMap { value -> [String] in if case .text(let words) = value.value { [value.label, words] } else { [value.label] } }
    }
}

/// The sessions that ran one protocol, and the runs of it without a session.
struct ProtocolShelf: Identifiable, Hashable, Sendable {
    enum ID: Hashable, Sendable { case saved(UUID), named(String) }

    let id: ID
    /// As it was called the last time it ran.
    let name: String
    /// Newest first.
    private(set) var pages: [RecordPage]

    var sessions: [Session] { pages.compactMap { if case .session(let session) = $0 { session } else { nil } } }

    /// One for each protocol, the one that ran last first. Old steps know only a name, so they join a
    /// protocol that ran under exactly that name, if there is one. `runs` are those from `outside`.
    static func all(from sessions: [Session], runs: [FollowedRun] = []) -> [ProtocolShelf] {
        let marks = RecordPage.all(sessions, runs).flatMap { page -> [(RecordPage, ProtocolMark)] in
            switch page {
            case .session(let session): session.protocolsRun.map { (page, $0) }
            case .run(let item): [(page, ProtocolMark(id: item.run.protocolID, name: item.name))]
            }
        }
        var owners: [String: Set<UUID>] = [:]
        for (_, mark) in marks { if let id = mark.id { owners[mark.name, default: []].insert(id) } }
        return marks.reduce(into: []) { shelves, item in
            let (page, mark) = item
            let same = owners[mark.name] ?? []
            let id: ID = (mark.id ?? (same.count == 1 ? same.first : nil)).map(ID.saved) ?? .named(mark.name)
            if let index = shelves.firstIndex(where: { $0.id == id }) {
                if shelves[index].pages.last?.id != page.id { shelves[index].pages.append(page) }
            } else {
                shelves.append(ProtocolShelf(id: id, name: mark.name, pages: [page]))
            }
        }
    }
}
