import Foundation

/// When Erlen may speak without being asked. The person chooses, and it starts as never.
enum SpeaksUp: String, CaseIterable, Sendable {
    case never, headphones, always

    static let key = "voice.speaksUp"
    static func saved(in defaults: UserDefaults = .standard) -> SpeaksUp {
        defaults.string(forKey: key).flatMap(SpeaksUp.init) ?? .never
    }
}

/// The one place that decides whether to say something unasked. It has no clock and no sound of its
/// own: both are passed in.
struct SpeakingRules {
    /// How things stand at one moment.
    struct Moment {
        var date: Date
        var setting: SpeaksUp
        var hasHeadphones: Bool
        /// Something is being said, asked or done by voice, or there is a phone call.
        var isBusy = false
        /// The last sound of someone talking, whoever it was. Only the time is known here.
        var lastTalk: Date?
    }

    /// More than this in one go is a speech.
    static let most = 3
    /// Lets a timer ring first, and gathers what lands at about the same time.
    static let gather: TimeInterval = 2
    /// Someone paused, so it is polite to start.
    static let pause: TimeInterval = 1.5
    /// A busy lab is never silent. After this long it is said anyway.
    static let patience: TimeInterval = 12

    /// "Not now." Lasts until the next session starts or ends.
    var isQuiet = false
    /// Said, or let go because he had to be silent. Neither comes back.
    private(set) var settled: Set<String>
    /// When something was first held back for someone talking.
    private var heldSince: Date?

    init(settled: Set<String> = []) { self.settled = settled }

    static func maySpeak(_ moment: Moment) -> Bool {
        switch moment.setting {
        case .never: false
        case .headphones: moment.hasHeadphones
        case .always: true
        }
    }

    /// What to say now, as one text. Nil if there is nothing, or it has to wait.
    mutating func next(_ updates: [SpokenUpdate], at moment: Moment) -> String? {
        let due = updates.filter { $0.isCurrent(at: moment.date) && !settled.contains($0.id) }
            .sorted { ($0.topic, $0.due, $0.id) < ($1.topic, $1.due, $1.id) }
        guard !due.isEmpty else {
            heldSince = nil
            return nil
        }
        // Putting headphones in later must not bring back everything that was missed.
        guard Self.maySpeak(moment), !isQuiet else {
            settled.formUnion(due.map(\.id))
            return nil
        }
        // Whatever goes out of date in the meantime is dropped by `isCurrent`.
        guard !moment.isBusy, due.contains(where: { moment.date.timeIntervalSince($0.due) >= Self.gather }) else { return nil }
        if let talk = moment.lastTalk, moment.date.timeIntervalSince(talk) < Self.pause {
            let since = heldSince ?? moment.date
            heldSince = since
            guard moment.date.timeIntervalSince(since) >= Self.patience else { return nil }
        }
        heldSince = nil
        let now = due.prefix(Self.most)
        settled.formUnion(now.map(\.id))
        return now.map { moment.hasHeadphones ? $0.text : $0.openText ?? $0.text }.joined(separator: " ")
    }
}
