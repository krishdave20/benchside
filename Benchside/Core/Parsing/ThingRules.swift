import Lexicon

/// "Add a bottle of 50 mg/mL kan in box A", "where's my kan" and "move the kan to the door".
/// The rules find out what is asked and never check what is saved. The feature does that.
struct ThingRules: Sendable {
    let scanner: Scanner
    let days: DayReader

    /// Longer openings come first, so that "what's inside" is not read as "what's in".
    private static let openings: [(String, ThingRequest.Action)] = [
        ("i've just made", .make), ("i just made", .make), ("we just made", .make), ("i made", .make),
        ("we made", .make), ("add", .make), ("save", .make), ("create", .make), ("make", .make), ("new", .make),
        ("get rid of", .remove), ("throw out", .remove), ("throw away", .remove), ("delete", .remove),
        ("remove", .remove), ("toss", .remove),
        ("rename", .change), ("move", .change), ("change", .change), ("update", .change), ("put", .change),
        ("where did i put", .find), ("where did we put", .find), ("where do i keep", .find),
        ("where do we keep", .find), ("where is", .find), ("where are", .find), ("where's", .find), ("wheres", .find),
        ("what did i make", .find), ("what did we make", .find), ("do i have any", .find), ("do we have any", .find),
        ("have i got any", .find), ("have we got any", .find), ("do i have", .find), ("do we have", .find),
        ("have i got", .find), ("what is inside", .find), ("what's inside", .find), ("what is in", .find),
        ("what's in", .find), ("whats in", .find), ("look for", .find), ("find me", .find), ("find", .find),
        ("show me", .open), ("open", .open),
    ] + spotOpenings.map { ($0, .find) }
    /// "What's the next free spot in box A?" The longer ones come first here too.
    private static let spotOpenings = ["what's the ", "whats the ", "what is the ", "the ", ""].flatMap { lead in
        ["next", "first"].flatMap { next in ["free", "empty"].map { "\(lead)\(next) \($0)" } }
    }
    /// These belong to other features, and a request about them is not about a bottle.
    private static let others: Set = [
        "timer", "timers", "alarm", "countdown", "note", "notes", "reminder", "protocol", "protocols", "step", "steps",
        "session", "calculation", "calculator", "tube", "tubes", "plate", "plates", "settings", "jokes", "voice",
    ]
    private static let bottleWords: Set = ["bottle", "bottles", "stock", "stocks"]
    private static let locationWords: Set = ["location", "locations", "place", "spot"]
    /// These are also part of the name: "Box A", "door shelf".
    static let containers: Set = ["box", "shelf", "freezer", "fridge", "drawer", "rack", "cabinet", "cupboard", "room"]
    private static let articles: Set = ["the", "a", "an", "my", "our", "another", "new", "some", "any", "of", "for", "is", "at"]
    private static let pronouns: Set = ["it", "that", "this", "them", "these", "those", "one", "everything", "out"]

    func parse(_ utterance: Utterance) -> Utterance.Result? {
        if let request = ReminderQuestion.parse(utterance) ?? FillWords.parse(utterance) ?? MaterialWords.parse(utterance) ?? LabRules(days: days).parse(utterance) { return (.thing(request), []) }
        let all = utterance.trimmed
        guard let (opening, action) = Self.openings.first(where: { utterance.starts(with: $0.0) }) else { return nil }
        let words = all.map(\.word)
        var rest = Array(all.dropFirst(opening.split(separator: " ").count))
        // "Add a tube of BSA to the freezer" is something to keep. "Add a tube" is not.
        let start = rest.firstIndex { !Self.articles.contains($0.word) } ?? 0
        let isTube = action == .make && rest.indices.contains(start + 2) && ["tube", "vial", "aliquot", "jar"].contains(rest[start].word)
            && rest[start + 1].word == "of" && words.contains(where: Self.containers.contains)
        if isTube { rest.removeSubrange(...(start + 1)) }
        guard isTube || !words.contains(where: Self.others.contains) else { return nil }
        // "Add 5 mL of the stock" is a step at the bench. Bottles have a concentration, not a volume.
        let hasAmount = scanner.elements(all).contains { element in
            element.duration != nil || element.measurement?.candidates.contains {
                switch $0 { case .volume, .mass: true; default: false }
            } ?? false
        }
        guard !hasAmount else { return nil }

        var request = ThingRequest(action: action)
        if let (day, range) = days.read(rest), action == .make || action == .find {
            request.details[.madeOn] = day
            rest.removeSubrange(range)
        }
        var issues: [ParseIssue] = []
        if action == .make || action == .change {
            guard takeConcentration(from: &rest, into: &request, &issues) else { return nil }
        }
        let isBottle = isTube || rest.contains { Self.bottleWords.contains($0.word) }
        // "Move the kan to the next free spot" is about the kan.
        let thing = action == .change || action == .make
            ? Self.split(rest, at: ["to", "as", "in", "into", "inside", "on"]).0 : rest
        let isLocation = thing.contains { Self.locationWords.contains($0.word) }
        request.kind = isBottle ? .stock : isLocation ? .location : nil

        let fits = switch action {
        case .make: make(&request, rest, opening, isTube: isTube)
        case .change: change(&request, rest, opening)
        case .find: find(&request, rest, opening)
        case .remove, .open: named(&request, rest)
        case .start, .end: false
        }
        return fits ? (.thing(request), issues) : nil
    }

    // MARK: One for each kind of request

    private func make(_ request: inout ThingRequest, _ rest: [Token], _ opening: String, isTube: Bool) -> Bool {
        let (thing, place) = Self.split(rest, at: isTube ? ["in", "into", "inside", "on", "to"] : ["in", "into", "inside", "on"])
        if request.kind == nil, thing.contains(where: { Self.containers.contains($0.word) }) { request.kind = .location }
        // "Make a 50 mg/mL stock" can be a calculation, and "add 5 mM DTT" a step at the bench.
        let isClear = isTube || request.kind == .location || thing.contains { ["bottle", "bottles"].contains($0.word) }
            || request.kind == .stock && opening != "make"
        let isMade = opening.hasSuffix("made") || opening == "save"
        guard isClear || isMade && request.details[.concentration] != nil else { return false }
        if request.kind == nil { request.kind = .stock }
        if let named = thing.firstIndex(where: { ["called", "named", "labeled", "labelled"].contains($0.word) }) {
            request.name = Self.name(Array(thing[(named + 1)...]), keepsNouns: true)
        } else {
            request.name = Self.name(thing)
            // "Add a box" names no box yet.
            if let name = request.name, Self.containers.contains(name.lowercased()) { request.name = nil }
        }
        if request.kind == .location { request.name = request.name.flatMap(Self.title) }
        request.details[.location] = place.flatMap { Self.name($0) }.map { .words($0) }
        return true
    }

    private func change(_ request: inout ThingRequest, _ rest: [Token], _ opening: String) -> Bool {
        switch opening {
        case "rename":
            let (thing, new) = Self.split(rest, at: ["to", "as"])
            guard named(&request, thing), let name = new.flatMap({ Self.name($0, keepsNouns: true) }) else { return false }
            request.details[.newName] = .words(Self.isContainer(name) ? Self.title(name) ?? name : name)
            return true
        case "move", "put":
            let (thing, place) = Self.split(rest, at: ["to", "in", "into", "inside", "on"])
            guard named(&request, thing), let words = place.flatMap({ Self.name($0) }) else { return false }
            request.details[.location] = .words(words)
            return true
        default:
            // "Change the kan to 25 mg/mL" leaves "the kan to" once the number is taken out.
            let (thing, place) = Self.split(rest, at: ["to", "in", "on"])
            guard named(&request, thing) else { return false }
            guard let words = place.flatMap({ Self.name($0) }) else {
                return request.kind != nil || request.details[.concentration] != nil
            }
            // "Change the media to LB" could mean anything, so it has to say more.
            guard request.details[.concentration] != nil else { return false }
            request.details[.location] = .words(words)
            return true
        }
    }

    private func find(_ request: inout ThingRequest, _ rest: [Token], _ opening: String) -> Bool {
        if Self.spotOpenings.contains(opening) {
            request.kind = .location
            request.name = "next free"
            request.details[.location] = Self.split(rest, at: ["in", "inside", "of", "on"]).1.flatMap { Self.name($0) }.map { .words($0) }
            return true
        }
        if opening.hasSuffix(" in") || opening.hasSuffix(" inside") {
            request.kind = .location
            return named(&request, rest)
        }
        let (thing, place) = Self.split(rest, at: ["in", "inside"])
        request.details[.location] = place.flatMap { Self.name($0) }.map { .words($0) }
        if opening.hasSuffix("make") {
            request.kind = .stock
            return thing.allSatisfy { Self.articles.contains($0.word) } && request.details[.madeOn] != nil
        }
        if thing.contains(where: { Self.pronouns.contains($0.word) }) { return false }
        request.name = Self.name(thing)
        return request.name != nil || request.kind == .stock && !request.details.isEmpty
    }

    private func named(_ request: inout ThingRequest, _ rest: [Token]) -> Bool {
        guard !rest.isEmpty, !rest.contains(where: { Self.pronouns.contains($0.word) }) else { return false }
        request.name = Self.name(rest)
        return request.name != nil || request.kind != nil
    }

    // MARK: Pieces

    /// False if two concentrations were said and it is not clear which one counts.
    private func takeConcentration(
        from rest: inout [Token], into request: inout ThingRequest, _ issues: inout [ParseIssue]
    ) -> Bool {
        let isVolume = PercentWords.isVolume(rest.map(\.word))
        var found: [(element: Element, detail: ThingRequest.Detail?)] = []
        for element in scanner.elements(rest) where element.measurement != nil {
            switch LabelReader.read(element, isVolume: isVolume) {
            case .label(let label): found.append((element, .concentration(label)))
            case .percent(let number): found.append((element, .percent(number)))
            case .none: found.append((element, nil))
            }
        }
        // "Change it from 50 to 25 mg/mL": the last one is the new one.
        let isFromTo = rest.contains { $0.word == "from" } && request.action == .change
        guard found.count <= 1 || isFromTo && found.count == 2 else { return false }
        if let last = found.last, let detail = last.detail {
            request.details[.concentration] = detail
            if let heard = last.element.colloquial { issues.append(.assumedNumber(heard)) }
        }
        for (element, _) in found.reversed() { rest.removeSubrange(element.tokens) }
        var used: Set = ["from"]
        if isVolume != nil { used.formUnion(["w", "v", "/", "weight", "volume", "by", "per"]) }
        rest.removeAll { used.contains($0.word) }
        return true
    }

    /// Cuts at the first of `words`, so "loading dye in box A in freezer 2" keeps both locations
    /// together.
    private static func split(_ tokens: [Token], at words: Set<String>) -> ([Token], [Token]?) {
        guard let cut = tokens.firstIndex(where: { words.contains($0.word) }) else { return (tokens, nil) }
        return (Array(tokens[..<cut]), Array(tokens[(cut + 1)...]))
    }

    /// The words as heard, without articles around them. "Bottle" is not part of a name, unless
    /// the person said that it is, as in "called media bottle".
    static func name(_ tokens: [Token], keepsNouns: Bool = false) -> String? {
        var words = tokens[...]
        if !keepsNouns { words = words.filter { !bottleWords.contains($0.word) && !locationWords.contains($0.word) }[...] }
        while let first = words.first, articles.contains(first.word) { words = words.dropFirst() }
        while let last = words.last, last.word != "a" && articles.contains(last.word) { words = words.dropLast() }
        return words.isEmpty ? nil : words.map(\.text).joined(separator: " ")
    }

    static func isContainer(_ name: String) -> Bool {
        name.lowercased().split(separator: " ").contains { containers.contains(String($0)) }
    }

    /// "box b" is written "Box B" on the lid.
    static func title(_ name: String) -> String? {
        let words = name.split(separator: " ").map(String.init)
        guard let first = words.first else { return nil }
        return ([first.prefix(1).uppercased() + first.dropFirst()] + words.dropFirst().map { $0.count == 1 ? $0.uppercased() : $0 })
            .joined(separator: " ")
    }
}
