import Foundation

/// What deleting the account does with each thing the app saves.
///
/// Anything new has to be decided on here. A new `ItemFile` does not compile without a rule, and
/// `EraseRuleTests` fails if a new setting has none.
enum EraseRule: Hashable {
    /// It is about the person, so it goes with the account.
    case always
    /// They made it, so it goes only if they pick it.
    case with(AccountEraser.Extra)
    /// How the app looks, talks and sorts. It says nothing about anybody.
    case stays

    static func rule(for file: ItemFile) -> EraseRule {
        switch file {
        case .stocks, .locations, .kits, .low, .recipes: .with(.bottles)
        case .sessions, .notes, .topics, .noteMarks, .meetings, .methods: .with(.sessions)
        // A run under way stays, like a session that is still running.
        case .protocols, .runs: .with(.protocols)
        case .pipettes, .tubes, .mixes, .plates: .with(.sheets)
        }
    }

    /// Nil if nobody has decided yet.
    static func rule(for setting: String) -> EraseRule? {
        if let rule = settings.first(where: { $0.value.contains(setting) })?.key { return rule }
        return families.first { setting.hasPrefix($0.key) }?.value
    }

    static let settings: [EraseRule: Set<String>] = [
        .always: [
            "profile", "calendars.on", "calendars.ticked", "calendars.leftOut",
            // Learned from what they did.
            "habits", "recentCalculators",
            // How they talk.
            "voice.readings",
            // They agreed to a microphone that stays open. The next person is asked first.
            "sessionEar", "voice.handsFree", "handsFreeFromSession",
        ],
        .with(.sessions): [
            "note.draft", "reportDraft", "week.dump.draft", "week.mentor", "week.catchUp.putAway", "extras.stamped",
        ],
        .with(.plans): ["day.plan", "leaving.list", "leaving.declined", "thaw.list", "reminders.list"],
        .with(.sheets): ["labels.name", "labels.first", "labels.last", "labels.done", "tally", "rotorPlaces"],
        .stays: [
            // Remembers that they were asked, so that nobody who deleted it is asked again.
            "account.offered",
            // Only the date, and the backup itself is a file somewhere else.
            "backup.lastSaved",
            "page.style", "paperStyle", "flaskLiquid", "flaskOutfit", "littleMovements", "jokesOff", "jokesQuiet",
            "accentChoice", "hapticsOff", "littleSounds", "flaskName", "usualUnits", "staggerGap", "habitsOff",
            "voice.chosen", "voice.speaksUp", "voice.speaksUp.settled", "shakeToTell",
            // Deleting an account must not open a muted microphone.
            "sessionMuted",
            // Which timers are on the Lock Screen. Running timers stay too, and it holds no names.
            "timers.outside",
            "extras.on", "extras.hidden", "extras.asked", "extras.tips", "extras.friends", "extras.bingo",
            "benchPins", "place.lastSize", "stock.order", "notesOrder", "sessionsOrder", "starters.hidden",
            "protocol.timer.startsWithStep",
        ],
    ]

    /// Names that end in what they are for. `calculator.` holds what was typed in each calculator.
    static let families: [String: EraseRule] = ["calculator.": .with(.sheets), "protocol.ready.lead.": .stays]

    /// Deletes what these rules cover from the settings store.
    static func clear(_ rules: Set<EraseRule>, in defaults: UserDefaults) {
        for key in defaults.dictionaryRepresentation().keys {
            if let rule = rule(for: key), rules.contains(rule) { defaults.removeObject(forKey: key) }
        }
    }
}
