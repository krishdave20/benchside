/// What a feature supplies so that it works by voice. The voice code hears, asks, reads back and
/// waits for the yes. The feature knows its own things and does the work.
@MainActor protocol ThingHandler: AnyObject {
    var kinds: Set<ThingRequest.Kind> { get }
    /// Names people gave their own things. They help the recognizer hear them.
    var names: [String] { get }

    /// Says what would happen, and changes nothing. It is called again after every answer, with
    /// the answer filled in. Nil means the request is not about this feature's things, which
    /// matters when no kind was said.
    func plan(_ request: ThingRequest) -> ThingPlan?

    /// Does it. Called only for a plan that was `ready`, and after the yes if one is needed.
    /// Things can change while a yes is awaited, so check again and throw if it no longer fits.
    func carryOut(_ request: ThingRequest) throws -> ThingOutcome

    /// "Next step", "back", "scratch that" and the like. Nil if it means nothing here now.
    func carryOut(_ command: RunCommand) -> ThingOutcome?
}

extension ThingHandler {
    func carryOut(_ command: RunCommand) -> ThingOutcome? { nil }
}

enum ThingPlan: Hashable, Sendable {
    /// Everything required is there. `readBack` says what will happen, with the numbers and units
    /// as they will be saved. Set `needsYes` for anything saved, changed or deleted: it is then asked about if it
    /// is a deletion or may have been misheard. `spoken` is
    /// the same for the voice, such as "milligrams per milliliter" for "mg/mL".
    case ready(readBack: String, spoken: String? = nil, needsYes: Bool)
    /// One required thing is missing, or an optional one was said and is not there, such as a
    /// location with an unknown name. Never report an optional one that was not said.
    case missing(ThingRequest.Field, question: String)
    /// Several things match. The pick comes back in `picked` under this field.
    case which(ThingRequest.Field, [ThingRequest.Choice])
    /// It cannot be done, and why, in words for the person.
    case refused(String)
}

struct ThingOutcome {
    /// Said and shown, such as "Your kan is in the fridge door."
    let message: String
    /// The same for the voice, if it should sound different from what is shown.
    var spoken: String?
    /// Takes it back, for "scratch that". Nil if it cannot be taken back.
    var undo: (@MainActor () -> Void)?
    /// Opens the same screen or form that touch uses. Nil if there is nothing to open.
    var open: (@MainActor () -> Void)?
    /// What a "yes" right after this would do.
    var offer: Intent?
}
