/// "It's in" and "next well", while a plate is filled or a master mix goes into its tube. Whole
/// phrases only, since "in" is part of nearly every other request. Plain "next" is a `RunCommand`,
/// because the steps of a protocol use it too.
enum FillWords {
    static let isIn = ThingRequest(action: .change, kind: .plate)
    /// Which of the things under way is meant. Never said: the voice code asks it.
    static let which = ThingRequest(action: .open, kind: .plate)

    private static let phrases: Set = [
        "in", "it's in", "its in", "it is in", "that's in", "thats in", "that is in", "that one's in", "that one is in", "this one's in",
        "next well", "next tube", "next reagent", "it's in next", "in next",
    ]

    static func parse(_ utterance: Utterance) -> ThingRequest? {
        phrases.contains(utterance.trimmed.map(\.word).joined(separator: " ")) ? isIn : nil
    }
}
