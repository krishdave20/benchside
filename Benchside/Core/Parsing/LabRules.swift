/// Short sentences about what is on the shelf: "I thawed the kan", "I added ethanol to the miniprep
/// kit". Like `ThingRules`, they never check what is saved.
struct LabRules {
    let days: DayReader

    func parse(_ utterance: Utterance) -> ThingRequest? { thaw(utterance) ?? kit(utterance) ?? low(utterance) ?? recipe(utterance) }

    // MARK: Thaws

    private static let thaws = ["i've just thawed", "i just thawed", "i've thawed", "i thawed", "we thawed", "just thawed", "thawed"]

    private func thaw(_ utterance: Utterance) -> ThingRequest? {
        guard var rest = Self.rest(utterance, after: Self.thaws) else { return nil }
        var request = ThingRequest(action: .change, kind: .stock)
        request.details[.thaws] = .count(1)
        takeDay(from: &rest, into: &request)
        request.name = ThingRules.name(rest)
        return request.name == nil ? nil : request
    }

    // MARK: Kits

    private static let added = ["i've just added", "i just added", "i've added", "i added", "we added", "add", "added"]
    private static let asked = [
        "what did i add to", "what did we add to", "what's been added to", "what has been added to", "what's been done to",
        "did i set up", "did we set up", "did i add", "did we add", "is", "has", "how is", "how's",
    ]
    private static let removed = ["delete", "remove", "throw out", "throw away", "toss", "get rid of"]

    private func kit(_ utterance: Utterance) -> ThingRequest? {
        guard utterance.words.contains("kit") else { return nil }
        if let request = kitDay(utterance) ?? kitDone(utterance) { return request }
        if let rest = Self.rest(utterance, after: ["add a kit called", "add a new kit called", "new kit called", "add a kit named", "new kit named"]) {
            return ThingRequest(action: .make, kind: .kit, name: ThingRules.name(rest, keepsNouns: true))
        }
        if var rest = Self.rest(utterance, after: Self.added) {
            var request = ThingRequest(action: .change, kind: .kit)
            takeDay(from: &rest, into: &request)
            // The last "to", so that "tris to the buffer to the miniprep kit" keeps its words.
            if let cut = rest.lastIndex(where: { $0.word == "to" }) {
                guard let name = Self.kitName(rest[(cut + 1)...]), let text = ThingRules.name(Array(rest[..<cut]), keepsNouns: true)
                else { return nil }
                request.name = name
                request.details[.text] = .words(text)
                return request
            }
            guard utterance.starts(with: "add"), request.details.isEmpty, let name = Self.kitName(rest[...]) else { return nil }
            return ThingRequest(action: .make, kind: .kit, name: name)
        }
        if let rest = Self.rest(utterance, after: Self.removed) {
            return Self.kitName(rest[...]).map { ThingRequest(action: .remove, kind: .kit, name: $0) }
        }
        if let rest = Self.rest(utterance, after: Self.asked) {
            // "Did I add ethanol to the miniprep kit?" is answered with everything on its list.
            let start = rest.lastIndex { $0.word == "to" }.map { $0 + 1 } ?? 0
            return Self.kitName(rest[start...], isLoose: true).map { ThingRequest(action: .find, kind: .kit, name: $0) }
        }
        return nil
    }

    /// The words before "kit". In a question more can follow: "is the miniprep kit set up?"
    static func kitName(_ tokens: ArraySlice<Token>, isLoose: Bool = false) -> String? {
        guard let kit = tokens.lastIndex(where: { $0.word == "kit" }), isLoose || kit == tokens.endIndex - 1 else { return nil }
        return ThingRules.name(Array(tokens[tokens.startIndex..<kit]), keepsNouns: true)
    }

    // MARK: Pieces

    /// What comes after the first opening that fits. Longer openings have to come first.
    static func rest(_ utterance: Utterance, after openings: [String]) -> [Token]? {
        openings.first(where: utterance.starts).map { Array(utterance.trimmed.dropFirst($0.split(separator: " ").count)) }
    }

    func takeDay(from rest: inout [Token], into request: inout ThingRequest) {
        guard let (day, range) = days.read(rest) else { return }
        request.details[.madeOn] = day
        rest.removeSubrange(range)
    }
}
