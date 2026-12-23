import Foundation

/// One line in the record. Sessions are made of these, and a note written outside a session is
/// one on its own.
///
/// Entries are saved as JSON under the names used here. Renaming a case or a property would make
/// saved sessions unreadable. Adding a case is fine.
struct LogEntry: Identifiable, Hashable, Codable, Sendable {
    enum Content: Hashable, Codable, Sendable {
        case note(Note)
        case calculation(LoggedCalculation)
        case timer(TimerEvent)
        case step(StepEvent)
        /// A single value, such as an annealing temperature.
        case reading(LoggedValue)
    }

    /// What an entry said before it was corrected.
    struct Earlier: Hashable, Codable, Sendable {
        let content: Content
        let correctedAt: Date
    }

    let id: UUID
    let at: Date
    private(set) var content: Content
    /// Oldest first, so the first one is the original.
    private(set) var earlier: [Earlier] = []
    /// Only for a note the person filed by itself. Optional, so older notes can be read.
    private var topic: UUID?
    private var topicChosen: Bool?

    init(id: UUID = UUID(), _ content: Content, at date: Date) {
        self.id = id
        self.content = content
        at = date
    }

    var values: [LoggedValue] { content.values }

    var note: Note? { if case .note(let note) = content { note } else { nil } }
    var isNote: Bool { note != nil }

    var home: NoteHome { topicChosen == true ? .chosen(topic) : .asSession }

    mutating func file(_ home: NoteHome) {
        switch home {
        case .asSession: (topic, topicChosen) = (nil, nil)
        case .chosen(let id): (topic, topicChosen) = (id, true)
        }
    }

    mutating func correct(to new: Content, at date: Date) {
        guard new != content else { return }
        earlier.append(Earlier(content: content, correctedAt: date))
        content = new
    }
}

/// Every kind of note. What sets a question for the PI apart from a quick line is a tag, so there
/// is one place to write and one place to look.
struct Note: Hashable, Codable, Sendable {
    enum Tag: String, Codable, Sendable, CaseIterable {
        /// To ask someone about.
        case question
        /// Everything still in your head at the end of the day.
        case dayEnd
        /// Spoken, so a word may have been misheard.
        case voice
        /// Something to do. `NoteMark` says if it is done.
        case toDo
        /// Something to try or think about.
        case idea
        /// A brain dump, in its exact words. What was sorted out of it are notes of their own.
        case dump
    }

    var text: String
    var tags: Set<Tag> = []

    init(_ text: String, tags: Set<Tag> = []) {
        self.text = text
        self.tags = tags
    }
}

struct LoggedCalculation: Hashable, Codable, Sendable {
    /// A saved bottle, as it was named that day. It may be renamed or thrown out later.
    struct Bottle: Hashable, Codable, Sendable {
        let id: UUID
        let name: String
    }

    let record: CalculationRecord
    /// The name shown with the calculation, if it has one.
    let reagent: String?
    /// Nil if the numbers were typed or spoken.
    let bottle: Bottle?

    init(_ record: CalculationRecord, reagent: String? = nil, bottle: Bottle? = nil) {
        self.record = record
        self.reagent = reagent
        self.bottle = bottle
    }
}

struct TimerEvent: Hashable, Codable, Sendable {
    enum Kind: Hashable, Codable, Sendable {
        case started(TimerProgram)
        case finished
        /// Taken off the board before its time was up.
        case stopped
    }

    let timer: TimerRun.ID
    let name: String?
    let kind: Kind
}

/// A step of a protocol that was done, skipped or stopped. The run keeps its own full record.
struct StepEvent: Hashable, Codable, Sendable {
    let run: ProtocolRun.ID
    let protocolName: String
    let step: RunStep
    /// The saved protocol, whatever it is called now. Nil in steps from before this was kept.
    var protocolID: UUID?
    /// The bottles taken for the run, as far as they were picked by then. Nil in older steps.
    var bottles: [UsedBottle]?
}
