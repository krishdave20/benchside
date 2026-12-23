/// "What can I make?" and "can I make the lysis buffer?". Only about recipes the person saved.
extension LabRules {
    private static let asksAll = ["what can i make", "what can we make", "what could i make"]
    private static let asksOne = [
        "can i make", "can we make", "do i have everything for", "do we have everything for", "do i have what i need for",
        "what am i missing for", "what are we missing for",
    ]

    func recipe(_ utterance: Utterance) -> ThingRequest? {
        if let rest = Self.rest(utterance, after: Self.asksAll) {
            let more: Set = ["with", "from", "right", "today", "my", "our", "the", "what", "i", "have", "we", "stocks", "bottles"]
            return rest.allSatisfy { more.contains($0.word) } ? ThingRequest(action: .find, kind: .recipe) : nil
        }
        // "Can I make 100 mL of 1% agarose?" is for the calculators.
        guard let rest = Self.rest(utterance, after: Self.asksOne), !rest.contains(where: \.isNumber) else { return nil }
        return ThingRules.name(rest, keepsNouns: true).map { ThingRequest(action: .find, kind: .recipe, name: $0) }
    }
}
