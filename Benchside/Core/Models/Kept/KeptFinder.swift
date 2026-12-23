import Foundation
import Lexicon

/// Searches everything saved, with plain rules.
struct KeptFinder: Sendable {
    let stocks: [Stock]
    let places: LocationList
    let lexicon: LabLexicon
    /// Newest first, like the notes.
    var sessions: [Session] = []
    var notes: [LogEntry] = []
    var topics = TopicList()
    /// Only the typed search looks through the rest, and for kits a question about a location.
    var kits: [ReagentKit] = []
    var recipes: [Recipe] = []
    var protocols: [SavedProtocol] = []
    var runs: [FollowedRun] = []
    var plates: [PlateMap] = []
    var meetings: [LabMeeting] = []

    func find(_ query: KeptQuery) -> KeptAnswer {
        guard let words = query.location else { return .found(things(query, in: nil)) }
        let matches = places.matching(words)
        switch matches.count {
        case 0: return .noSuchLocation(words)
        case 1: return .found(things(query, in: matches[0].id))
        default: return .whichLocation(matches)
        }
    }

    /// The same search once the person has said which location they meant.
    func things(_ query: KeptQuery, in location: UUID?) -> [KeptThing] {
        var found: [KeptThing] = []
        if query.kinds.contains(.stock) {
            var bottles = query.name.map(self.bottles(named:)) ?? stocks
            if let location { bottles = bottles.filter { places.contains($0.location, in: location) } }
            if let days = query.made { bottles = bottles.filter { $0.made.map(days.contains) ?? false } }
            found += sorted(bottles).map(KeptThing.stock)
        }
        // By name, kits belong to another handler. In a location they are part of what is there.
        if query.kinds.contains(.kit), query.name == nil, query.made == nil, let location {
            found += named(kits, \.name) { places.contains($0.location, in: location) }.map(KeptThing.kit)
        }
        // A location has no date, so it cannot answer a question about when.
        if query.kinds.contains(.location), query.made == nil {
            var some = query.name.map(places.matching) ?? places.outline.map(\.location)
            if let location { some = some.filter { $0.id != location && places.contains($0.id, in: location) } }
            found += some.map(KeptThing.location)
        }
        return found + record(query, in: location)
    }

    /// Everything that fits what is typed so far, one kind after the other. The last word may be
    /// half finished.
    func search(_ typed: String) -> [KeptThing] {
        let words = Words(typed)
        guard !words.isEmpty else { return [] }
        let same = Set(bottles(named: typed).map(\.id))
        let bottles = stocks.filter { same.contains($0.id) || words.fit([$0.name, $0.note].compactMap(\.self)) }
        var found = named(protocols, \.content.name) { words.fit($0.content.searchTexts) }.map(KeptThing.savedProtocol)
        let record = record(KeptQuery(name: typed), in: nil)
        // A run is listed by itself unless a session it has steps in is already here.
        let told: Set<ProtocolRun.ID> = record.reduce(into: []) { ids, thing in
            if case .session(let session) = thing { ids.formUnion(session.runs) }
        }
        found += runs.filter { $0.hasRecord && !told.contains($0.id) && words.fit($0.searchTexts) }
            .sorted { $0.run.startedAt > $1.run.startedAt }.map(KeptThing.run)
        found += record
        found += meetings.filter { words.fit($0.points.map(\.words) + [$0.heard].compactMap(\.self)) }
            .sorted { $1.isBefore($0) }.map(KeptThing.meeting)
        found += named(plates, \.name) { words.fit([$0.name] + $0.samples.map(\.name)) }.map(KeptThing.plate)
        found += sorted(bottles).map(KeptThing.stock)
        found += places.outline.map(\.location).filter { words.fit([$0.name]) }.map(KeptThing.location)
        found += named(kits, \.name) { words.fit([$0.name] + $0.setup.map(\.text)) }.map(KeptThing.kit)
        found += named(recipes, \.name) { words.fit([$0.name] + $0.parts.map(\.name)) }.map(KeptThing.recipe)
        return found
    }

    /// The ones that fit, in order of name.
    private func named<Item>(_ items: [Item], _ name: KeyPath<Item, String>, fits: (Item) -> Bool) -> [Item] {
        items.filter(fits).sorted { $0[keyPath: name].localizedStandardCompare($1[keyPath: name]) == .orderedAscending }
    }

    /// Topics, sessions and notes.
    private func record(_ query: KeptQuery, in location: UUID?) -> [KeptThing] {
        guard location == nil else { return [] }
        let words = query.name.map(Words.init)
        func fits(_ texts: @autoclosure () -> [String]) -> Bool { words.map { !$0.isEmpty && $0.fit(texts()) } ?? true }
        func isThen(_ date: Date) -> Bool { query.made.map { $0.contains(CalendarDay(date)) } ?? true }
        var found: [KeptThing] = []
        if query.kinds.contains(.topic), query.made == nil {
            found += topics.outline.filter { fits([$0.name]) }.map(KeptThing.topic)
        }
        if query.kinds.contains(.session) {
            found += sessions.filter { session in
                isThen(session.startedAt) && fits(session.searchTexts + [topics.label(session.topic)].compactMap(\.self))
            }.map(KeptThing.session)
        }
        if query.kinds.contains(.note) {
            let filing = NoteFiling(sessions: sessions, topics: topics)
            found += notes.filter { note in
                isThen(note.at) && fits([note.note?.text, topics.label(filing.topic(of: note))].compactMap(\.self))
            }.map(KeptThing.note)
        }
        return found
    }

    /// Bottles of that reagent under any of its names. Only if there are none, bottles that have
    /// all the words in their name, so "loading dye" finds "6X loading dye". Good enough to show
    /// someone, and never used to fill in a concentration. `StockLookup` does that.
    func bottles(named name: String) -> [Stock] {
        let same = stocks.filter { lexicon.isSameName($0.name, name) }
        guard same.isEmpty else { return same }
        let wanted = Self.words(name)
        guard !wanted.isEmpty else { return [] }
        return stocks.filter { wanted.isSubset(of: Self.words($0.name)) }
    }

    private static func words(_ text: String) -> Set<String> {
        Set(text.lowercased().split { !$0.isLetter && !$0.isNumber }.map(String.init))
            .subtracting(["my", "the", "a", "an", "of", "bottle", "bottles", "stock"])
    }

    /// Newest first, then by name. Bottles with no date go last.
    private func sorted(_ bottles: [Stock]) -> [Stock] {
        bottles.sorted { a, b in
            if a.made != b.made {
                guard let one = a.made else { return false }
                return b.made.map { one > $0 } ?? true
            }
            return a.name.lowercased().localizedStandardCompare(b.name.lowercased()) == .orderedAscending
        }
    }
}

private extension ProtocolContent {
    var searchTexts: [String] { [name, notes] + materials.map(\.name) + steps.flatMap { [$0.name, $0.notes] } }
}

private extension FollowedRun {
    /// Its name, its steps, and everything the person wrote during it.
    var searchTexts: [String] {
        [name] + run.steps.flatMap { step -> [String] in
            switch step.outcome {
            case .skipped(let why?, _), .stopped(let why?, _): [step.step.name, why]
            default: [step.step.name]
            }
        } + run.changes.compactMap { if case .noted(_, let text) = $0.kind { text } else { nil } }
    }
}

/// Words to look for. Each has to begin some word of the text, so "mini" finds "Miniprep" and "amp"
/// does not find "sample". Capitals and accents make no difference.
private struct Words {
    private let words: [String]

    init(_ text: String) { words = Self.split(text) }

    var isEmpty: Bool { words.isEmpty }

    func fit(_ texts: [String]) -> Bool {
        let there = texts.flatMap(Self.split)
        return words.allSatisfy { word in there.contains { $0.hasPrefix(word) } }
    }

    private static func split(_ text: String) -> [String] {
        text.folding(options: [.caseInsensitive, .diacriticInsensitive, .widthInsensitive], locale: nil)
            .split { !$0.isLetter && !$0.isNumber }.map(String.init)
    }
}
