/// "Do I have everything for the miniprep?", "what do I need to get out?" and "where's the ethanol for
/// this?". They are about what a protocol lists. The last one needs "for this", since without it the
/// question is about any bottle.
enum MaterialWords {
    private static let have = [
        "do i have everything i need", "do we have everything we need", "do i have everything", "do we have everything",
        "have i got everything", "have we got everything", "do i have all the materials", "do we have all the materials",
        "do i have what i need", "do we have what we need",
    ]
    private static let getOut = [
        "what do i need to get out", "what do we need to get out", "what do i need to take out", "what do we need to take out",
        "what do i have to get out", "what should i get out", "what should i take out", "what do i get out",
    ]
    private static let find = [
        "where did i put", "where do i keep", "where do we keep", "where is", "where are", "where's", "wheres",
    ]
    private static let this: Set = ["this", "this protocol", "this run", "this one", "it"]

    static func parse(_ utterance: Utterance) -> ThingRequest? {
        if let rest = LabRules.rest(utterance, after: getOut) { return about(rest, ThingRequest(action: .open, kind: .materials)) }
        if let rest = LabRules.rest(utterance, after: have) { return about(rest, ThingRequest(action: .find, kind: .materials)) }
        if let rest = LabRules.rest(utterance, after: find) {
            guard let cut = rest.lastIndex(where: { $0.word == "for" }), rest[(cut + 1)...].first?.word == "this",
                this.contains(words(rest[(cut + 1)...])), let name = ThingRules.name(Array(rest[..<cut]), keepsNouns: true)
            else { return nil }
            return ThingRequest(action: .find, kind: .materials, details: [.text: .words(name)])
        }
        return nil
    }

    /// Nothing after it, "for this", or "for the miniprep". Anything else is another question.
    private static func about(_ rest: [Token], _ request: ThingRequest) -> ThingRequest? {
        guard let first = rest.first else { return request }
        guard first.word == "for" else { return nil }
        if this.contains(words(rest.dropFirst())) { return request }
        guard let name = ThingRules.name(Array(rest.dropFirst()), keepsNouns: true) else { return nil }
        var request = request
        request.name = name
        return request
    }

    private static func words(_ tokens: some Collection<Token>) -> String { tokens.map(\.word).joined(separator: " ") }
}
