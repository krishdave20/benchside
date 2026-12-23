/// One thing Erlen says, with the face and the move that go with it. The words are the website's,
/// and so is the order.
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

    /// After the last one it starts over.
    static func poke(_ count: Int) -> Reply { pokes[count % pokes.count] }

    static func wearing(_ outfit: FlaskOutfit) -> Reply {
        outfit == .none ? backToNormal : Reply(key: "meet.pick.\(outfit.rawValue)")
    }

    static func filled(with liquid: FlaskLiquid) -> Reply {
        liquid == .copperSulfate ? backToNormal : Reply(key: "meet.pick.\(liquid.rawValue)")
    }

    /// Everything he can say in the bubble.
    static let all = [hello, backToNormal] + pokes
        + FlaskOutfit.allCases.filter { $0 != .none }.map(wearing)
        + FlaskLiquid.allCases.filter { $0 != .copperSulfate }.map(filled)
}
