/// "That's the last of the kan", "we're low on filter tips" and "what are we low on?".
extension LabRules {
    private static let isLow: [String] = {
        let people = ["we're", "i'm", "we are", "i am"]
        return people.flatMap { who in
            ["running low on", "low on", "almost out of", "nearly out of", "out of"].map { "\(who) \($0)" }
        } + [
            "running low on", "we ran out of", "i ran out of", "that's the last of", "that was the last of",
            "this is the last of", "this was the last of", "we need to order", "i need to order", "we need to reorder",
        ]
    }()
    private static let asksLow = [
        "what are we running low on", "what am i running low on", "what are we low on", "what am i low on",
        "what's running low", "what is running low", "what are we out of", "what do we need to order", "what do i need to order",
        "what's on the running low list", "what's on the low list",
    ]
    private static let restocked = ["we got more", "i got more", "we've got more", "i've got more", "we bought more", "i bought more"]

    func low(_ utterance: Utterance) -> ThingRequest? {
        if let rest = Self.rest(utterance, after: Self.asksLow) {
            return rest.isEmpty ? ThingRequest(action: .find, kind: .lowItem) : nil
        }
        if let rest = Self.rest(utterance, after: Self.isLow) { return Self.low(.make, rest) }
        if let rest = Self.rest(utterance, after: Self.restocked) { return Self.low(.remove, rest) }
        // "Add filter tips to the low list", "take the kan off the list".
        if let rest = Self.rest(utterance, after: ["add", "put"]), let thing = Self.before(["to", "on"], rest) {
            return Self.low(.make, thing)
        }
        if let rest = Self.rest(utterance, after: ["take", "cross", "remove"]), let thing = Self.before(["off", "from"], rest) {
            return Self.low(.remove, thing)
        }
        return nil
    }

    private static func low(_ action: ThingRequest.Action, _ rest: [Token]) -> ThingRequest? {
        ThingRules.name(rest, keepsNouns: true).map { ThingRequest(action: action, kind: .lowItem, name: $0) }
    }

    /// The thing in "kan off the running low list". Nil unless it ends with that list, because
    /// there are other lists.
    private static func before(_ words: Set<String>, _ rest: [Token]) -> [Token]? {
        guard let cut = rest.lastIndex(where: { words.contains($0.word) }) else { return nil }
        let list = rest[(cut + 1)...].map(\.word).filter { $0 != "the" && $0 != "my" && $0 != "our" }
        return [["low", "list"], ["running", "low", "list"], ["order", "list"], ["shopping", "list"]].contains(list)
            ? Array(rest[..<cut]) : nil
    }
}
