/// "Ethanol added to the miniprep kit", "I opened the miniprep kit" and "when did I open it?".
extension LabRules {
    /// What `details[.text]` says when a kit was opened. Everything else there is something added.
    static let opened = "opened"

    private static let opens = ["i've just opened", "i just opened", "we just opened", "i've opened", "i opened", "we opened", "just opened", "opened"]
    /// Before "added", these make it a question, a plan or a condition, and not something that was done.
    private static let notDone: Set = [
        "if", "when", "whenever", "before", "after", "once", "until", "unless", "should", "must", "will", "would", "could", "can", "may",
        "might", "to", "be", "need", "needs", "want", "remember", "how", "what", "who", "why", "where", "which", "did", "does", "do",
        "is", "are", "was", "were", "has", "have", "had", "i", "we", "you", "no", "nothing", "nobody", "without",
    ]

    /// Opening a kit, or something added to it with the thing said first.
    func kitDone(_ utterance: Utterance) -> ThingRequest? {
        var request = ThingRequest(action: .change, kind: .kit)
        if var rest = Self.rest(utterance, after: Self.opens) {
            takeDay(from: &rest, into: &request)
            guard let name = Self.kitName(rest[...]) else { return nil }
            request.name = name
            request.details[.text] = .words(Self.opened)
            return request
        }
        var rest = utterance.trimmed
        takeDay(from: &rest, into: &request)
        guard let (what, name) = Self.added(rest), let text = ThingRules.name(what, keepsNouns: true) else { return nil }
        request.name = name
        request.details[.text] = .words(text)
        return request
    }

    /// "When did I open the miniprep kit?" and "when was ethanol added to the miniprep kit?".
    func kitDay(_ utterance: Utterance) -> ThingRequest? {
        guard utterance.words.contains("kit") else { return nil }
        var request = ThingRequest(action: .find, kind: .kit)
        if let rest = Self.rest(utterance, after: ["when did i open", "when did we open"]) {
            request.name = Self.kitName(rest[...])
            request.details[.text] = .words(Self.opened)
        } else if let rest = Self.rest(utterance, after: ["when did i add", "when did we add"]) {
            guard let cut = rest.lastIndex(where: { $0.word == "to" }), let text = ThingRules.name(Array(rest[..<cut]), keepsNouns: true)
            else { return nil }
            request.name = Self.kitName(rest[(cut + 1)...])
            request.details[.text] = .words(text)
        } else if let rest = Self.rest(utterance, after: ["when was", "when were"]) {
            if rest.last?.word == Self.opened {
                request.name = Self.kitName(rest.dropLast())
                request.details[.text] = .words(Self.opened)
            } else if let (what, name) = Self.added(rest), let text = ThingRules.name(what, keepsNouns: true) {
                request.name = name
                request.details[.text] = .words(text)
            }
        }
        return request.name == nil ? nil : request
    }

    /// The two halves of "ethanol was added to the miniprep kit".
    private static func added(_ rest: [Token]) -> (what: [Token], kit: String)? {
        guard let verb = rest.lastIndex(where: { $0.word == "added" }), verb + 1 < rest.count, rest[verb + 1].word == "to",
            let name = kitName(rest[(verb + 2)...])
        else { return nil }
        var what = rest[..<verb]
        while let last = what.last, ["just", "been", "was", "were", "has", "have", "is", "are", "got"].contains(last.word) { what.removeLast() }
        guard !what.isEmpty, !what.contains(where: { notDone.contains($0.word) }) else { return nil }
        return (Array(what), name)
    }
}
