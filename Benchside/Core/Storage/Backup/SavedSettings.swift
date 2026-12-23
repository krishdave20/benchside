import Foundation

/// The small things kept in the phone's settings store: the profile, choices, and drafts.
///
/// Anything new that is saved there has to be added to one of these lists. `BackupCoverageTests`
/// reads the source code and fails if a name is in neither.
enum SavedSettings {
    static let backedUp: Set<String> = [
        // The person
        "profile", "account.offered",
        // Words somebody typed
        "note.draft", "reportDraft", "week.dump.draft", "week.mentor", "leaving.list", "day.plan", "thaw.list", "reminders.list",
        "labels.name", "labels.first", "labels.last", "labels.done", "tally", "rotorPlaces", "staggerGap",
        // How the app looks and talks
        "page.style", "paperStyle", "flaskLiquid", "flaskOutfit", "littleMovements", "jokesOff", "jokesQuiet",
        "accentChoice", "hapticsOff", "littleSounds", "flaskName", "usualUnits",
        "voice.chosen", "voice.handsFree", "voice.speaksUp", "shakeToTell",
        // The fun extras, all off until chosen
        "extras.on", "extras.hidden", "extras.asked", "extras.stamped", "extras.tips", "extras.friends", "extras.bingo",
        // What he already said. It goes by the names of timers and runs, which are in the backup too.
        "voice.speaksUp.settled",
        // What was picked last, hidden or turned down
        "habits", "habitsOff", "recentCalculators", "benchPins", "place.lastSize", "stock.order", "notesOrder", "sessionsOrder",
        "starters.hidden", "leaving.declined",
        "week.catchUp.putAway", "protocol.timer.startsWithStep", "handsFreeFromSession", "sessionEar",
    ]

    /// Names that end in what they are for, such as `calculator.dilution`.
    static let backedUpFamilies = ["calculator.", "protocol.ready.lead."]

    /// Only true of this phone, so a backup leaves them out. A restore doesn't touch them either.
    ///
    /// The iPhone names calendars and events for itself, so on another phone the ticks and the events
    /// left out of the plan would point at nothing. The switch goes with them: only turning it on asks
    /// to read the calendars, and that has to happen on each phone.
    ///
    /// The `EventLink` in a lab meeting does stay in the backup. It also has the name the calendar's
    /// server gave the event, which is the same on every phone. Where nothing fits, it does nothing.
    ///
    /// A mute belongs to the session that is running on this phone, and `timers.outside` to what is on its
    /// Lock Screen.
    ///
    /// `voice.readings` is what was heard when somebody read lines aloud. It says how they talk, so it
    /// stays on the phone they read them to.
    static let leftOut: Set<String> = [
        "backup.lastSaved", "sessionMuted", "calendars.on", "calendars.ticked", "calendars.leftOut", "timers.outside",
        "voice.readings",
    ]

    /// For taking screenshots and pictures, from the launch and never saved.
    static let leftOutFamilies = ["shot.", "ERLEN_"]

    static func isBackedUp(_ name: String) -> Bool {
        backedUp.contains(name) || backedUpFamilies.contains { name.hasPrefix($0) }
    }

    static func isKnown(_ name: String) -> Bool {
        isBackedUp(name) || leftOut.contains(name) || leftOutFamilies.contains { name.hasPrefix($0) }
    }

    // MARK: Reading and writing

    /// Only what the person changed. The defaults are the app's own and are not saved.
    static func read(from defaults: UserDefaults) -> [String: SettingValue] {
        defaults.dictionaryRepresentation().filter { isBackedUp($0.key) }.compactMapValues(SettingValue.init)
    }

    /// Makes the settings the same as in the backup. One the backup never looked for stays as it is, and
    /// a name this app does not know is not written.
    static func write(_ backup: Backup, to defaults: UserDefaults) {
        let covered = Set(backup.settingsLookedFor)
        for name in defaults.dictionaryRepresentation().keys where isBackedUp(name) && backup.settings[name] == nil {
            if covered.contains(name) || covered.contains(where: { $0.hasSuffix(".") && name.hasPrefix($0) }) {
                defaults.removeObject(forKey: name)
            }
        }
        for (name, value) in backup.settings where isBackedUp(name) { defaults.set(value.object, forKey: name) }
        // Written out now, so the restore is not called finished before it is.
        defaults.synchronize()
    }
}

/// A value from the settings store, with its type, so a whole number comes back as one.
enum SettingValue: Codable, Equatable, Sendable {
    case flag(Bool), whole(Int), decimal(Double), text(String), list([String]), date(Date), data(Data)

    init?(_ object: Any) {
        switch object {
        case let text as String: self = .text(text)
        case let list as [String]: self = .list(list)
        case let date as Date: self = .date(date)
        case let data as Data: self = .data(data)
        case let number as NSNumber:
            // All three are the same class here, and only this tells them apart.
            if CFGetTypeID(number) == CFBooleanGetTypeID() {
                self = .flag(number.boolValue)
            } else {
                self = CFNumberIsFloatType(number) ? .decimal(number.doubleValue) : .whole(number.intValue)
            }
        default: return nil
        }
    }

    var object: Any {
        switch self {
        case .flag(let value): value
        case .whole(let value): value
        case .decimal(let value): value
        case .text(let value): value
        case .list(let value): value
        case .date(let value): value
        case .data(let value): value
        }
    }
}
