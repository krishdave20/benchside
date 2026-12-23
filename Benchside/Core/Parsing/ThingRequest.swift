import Foundation

/// A spoken request about something the person keeps: "add a bottle of kan", "what's in box A",
/// "next step". One shape for every feature, so there is one parser, one read-back and one yes.
struct ThingRequest: Hashable, Sendable {
    enum Action: String, Hashable, Sendable, CaseIterable {
        /// Changes something, so it is read back and waits for a yes.
        case make, change, remove
        /// Only looks or opens a screen, so it goes ahead at once.
        case find, open
        /// Starts or ends something that runs: a session, a protocol, a rack being filled.
        case start, end
    }

    enum Kind: String, Hashable, Sendable, CaseIterable {
        case stock, location, tubes, plate, freezerBox, session, savedProtocol, note
        case kit, lowItem, recipe
        /// What a protocol lists, next to what is saved.
        case materials
    }

    let action: Action
    /// Nil if it was not said. "Where's my kan" could be a bottle or a box.
    var kind: Kind?
    /// What the person called it, as heard. Nil means "it", or that it has to be asked for.
    var name: String?
    /// Only what was said. Something missing is never filled in here.
    var details: [Field: Detail] = [:]
    /// What the person picked when more than one thing matched, by the field that was unclear.
    var picked: [Field: Choice.ID] = [:]

    enum Field: String, Hashable, Sendable, CaseIterable {
        /// The thing itself. Has no detail, only a pick.
        case name
        case concentration, location, count, newName, madeOn, initials, text
        /// A count of thaws to add to a bottle. Never asked for.
        case thaws
    }

    enum Detail: Hashable, Sendable {
        /// The number and unit exactly as said, because they have to match the label.
        case concentration(LabelConcentration)
        /// The label gives no concentration, and the person said so.
        case noConcentration
        /// "Ten percent", before it is clear if that is by weight or by volume.
        case percent(Double)
        case count(Int)
        /// A location, a new name, initials or a note, exactly as heard.
        case words(String)
        case day(CalendarDay)
        /// Such as "last week", to search by.
        case days(ClosedRange<CalendarDay>)
    }

    /// One of several things that match, worded so that people can tell them apart.
    struct Choice: Hashable, Sendable, Identifiable {
        let id: UUID
        /// Such as "Kan, 50 mg/mL, fridge door".
        let label: String
        /// The same for the voice, if it should sound different from what is shown.
        var spoken: String?
    }
}
