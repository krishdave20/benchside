/// "Do I have a protocol for a western blot?" and "do we have a western blot protocol?"
/// Only a question. Starting one is asked for in other words.
enum GuideQuestion {
    private static let openings = [
        "do i have", "do we have", "have i got", "have we got", "do you have", "is there", "are there",
    ]
    private static let protocolWords: Set = ["protocol", "protocols"]
    private static let small: Set = ["a", "an", "any", "the", "my", "our", "saved"]

    static func parse(_ utterance: Utterance) -> ThingRequest? {
        guard let opening = openings.first(where: { utterance.starts(with: $0) }) else { return nil }
        let rest = utterance.trimmed.dropFirst(opening.split(separator: " ").count).drop { small.contains($0.word) }
        let said: ArraySlice<Token>
        if let first = rest.first, protocolWords.contains(first.word) {
            guard let next = rest.dropFirst().first, next.word == "for" || next.word == "on" else { return nil }
            said = rest.dropFirst(2)
        } else if let last = rest.last, protocolWords.contains(last.word) {
            said = rest.dropLast()
        } else {
            return nil
        }
        guard let name = Utterance.name(said) else { return nil }
        return ThingRequest(action: .find, kind: .savedProtocol, name: name)
    }
}
