/// One thing Erlen says, with the face and the move that go with it. Most of the words are the
/// website's, and so is the order of the pokes.
struct Reply: Equatable {
    let key: String
    var mood = Labware.Mood.happy
    var move = Move.hop

    static let hello = Reply(key: "meet.hello")
    static let backToNormal = Reply(key: "meet.pick.normal")

    static let pokes = [
        Reply(key: "meet.poke.1"),
        Reply(key: "meet.poke.2", mood: .unsure),
        Reply(key: "meet.poke.3", mood: .unsure, move: .squash),
        Reply(key: "meet.poke.4", move: .ring),
        Reply(key: "meet.poke.5", mood: .thinking),
        Reply(key: "meet.poke.6", mood: .unsure, move: .squash),
        Reply(key: "meet.poke.7", move: .spin),
        Reply(key: "meet.poke.8"),
        Reply(key: "meet.poke.9", mood: .asleep, move: .squash),
        Reply(key: "meet.poke.10", mood: .thinking),
    ]

    static let itIsBroth = Reply(key: "meet.poke.broth", mood: .unsure)

    /// After the last one it starts over. Full of broth, he gets a little touchy at the second poke.
    static func poke(_ count: Int, filledWith liquid: FlaskLiquid) -> Reply {
        guard liquid == .lbBroth else { return pokes[count % pokes.count] }
        let touchy = pokes.prefix(1) + [itIsBroth] + pokes.dropFirst()
        return touchy[count % touchy.count]
    }

    static func wearing(_ outfit: FlaskOutfit) -> Reply {
        outfit == .none ? backToNormal : Reply(key: "meet.pick.\(outfit.rawValue)")
    }

    static func filled(with liquid: FlaskLiquid) -> Reply { Reply(key: "meet.pick.\(liquid.rawValue)") }

    /// Everything he can say in the bubble.
    static let all = [hello, backToNormal, itIsBroth] + pokes
        + FlaskOutfit.allCases.filter { $0 != .none }.map(wearing)
        + FlaskLiquid.allCases.map(filled)
}
