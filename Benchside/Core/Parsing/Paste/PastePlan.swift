import Foundation

/// One thing that pasted text turns into.
enum PastedThing: Hashable, Sendable {
    case stock(Stock)
    case kit(ReagentKit)
    case low(LowItem)
    case location(Location)
    /// For a recipe or a master mix, which are still being written.
    case part(name: String, number: Double, unit: String)
    case sample(name: String, wells: [Well])
    case words(String)
}

/// What is saved already, to compare with, and where the new things go.
struct PasteShelf: Sendable {
    var stocks: [Stock] = []
    var kits: [ReagentKit] = []
    var low: [LowItem] = []
    var places = LocationList()
    /// Pasted bottles with no location of their own go in this one.
    var box: UUID?
    /// Spots that something is in, whatever it is.
    var filled: Set<Place> = []
    /// Names that are on the list already, for lists of only names or words.
    var names: [String] = []
    var grid: GridShape?
    /// Wells of the plate that are spoken for.
    var taken: Set<Well> = []
    /// What a kit's line says on the day it was opened.
    var opened = ""
    var today = CalendarDay.today
}

/// Pasted text held against what is saved: what each row becomes, what is still missing, and what
/// could not be used. Made again after every change.
struct PastePlan: Sendable {
    enum Need: Hashable, Sendable {
        case name, amount
        case unit(Double), percent(Double)
        case unclear(String)
        case notPositive, overOneHundredPercent
    }

    enum Notice: Hashable, Sendable {
        /// This one is on the list already, or is twice in the text. Never saved a second time.
        case saved, repeated
        /// Something much like it is saved. The person decides.
        case similar
        /// A bottle without a concentration. That is fine, and easy to add if it was forgotten.
        case noStrength
        case ticked
        /// These stay as text in the note.
        case dayOpen(String), notADay(String), notYet(String)
        case spotTaken(String), noSuchSpot(String)
        case severalPlaces(String), noPlace(String)
        /// These are not saved, because a location has no note.
        case size(String), kind(String)
    }

    struct Item: Identifiable, Hashable, Sendable {
        /// The row it comes from, or the first of several.
        let id: Int
        var name: String
        var thing: PastedThing?
        var need: Need?
        var notices: [Notice] = []
        var leftOut: [String] = []
        /// What else is on a row that still needs something, so it can be seen meanwhile.
        var rest: [String] = []
        /// False for one that is on the list already.
        var canAdd = true
        var isSkipped = false
        var isReady: Bool { thing != nil && need == nil && !isSkipped }
    }

    struct DayQuestion: Hashable, Sendable {
        let text: String
        let days: [DayOrder: CalendarDay]
    }

    private(set) var items: [Item] = []
    /// Made on the way, for things that are kept there. Outer ones first.
    private(set) var newPlaces: [Location] = []
    /// Set if locations are missing, also while the person does not want them made.
    private(set) var missingPlaces: [String] = []
    /// The first of each, to ask once for the whole list.
    private(set) var dayQuestion: DayQuestion?
    private(set) var bareNumber: Double?
    private(set) var barePercent: Double?

    var ready: [Item] { items.filter(\.isReady) }
    var waiting: [Item] { items.filter { $0.need != nil && !$0.isSkipped } }

    init(_ sheet: PasteSheet, shelf: PasteShelf) {
        ask(sheet)
        var places = PastePlaces(shelf.places, adds: sheet.addsLocations)
        items = switch sheet.kind {
        case .stocks: Self.stocks(sheet, shelf, &places)
        case .kits: Self.kits(sheet, shelf, &places)
        case .low: Self.low(sheet, shelf)
        case .locations: Self.locations(sheet, &places)
        case .ingredients, .mix: Self.parts(sheet, shelf)
        case .samples: Self.samples(sheet, shelf)
        case .words: Self.words(sheet, shelf)
        }
        newPlaces = places.new
        missingPlaces = places.missing
    }

    /// Looks through every row, whether it is skipped or not, so a question never comes and goes.
    private mutating func ask(_ sheet: PasteSheet) {
        for row in sheet.table.rows {
            for field in [PasteField.made, .opened, .expires] where dayQuestion == nil && sheet.column(field) != nil {
                guard let text = sheet.line(row, field), case .unclear(let days) = PastedDay(text) else { continue }
                dayQuestion = DayQuestion(text: text, days: days)
            }
            guard sheet.kind.fields.contains(.amount), sheet.answers[row.id]?[.unit] == nil else { continue }
            var open = sheet
            (open.unit, open.percent) = (nil, nil)
            switch open.amount(row) {
            case .noUnit(let number): bareNumber = bareNumber ?? number
            case .percent(let number): barePercent = barePercent ?? number
            case .none:
                if case .percent(let number)? = open.line(row, .name).flatMap({ PastedAmount.split(name: $0, units: open.units(row)) })?.amount {
                    barePercent = barePercent ?? number
                }
            default: break
            }
        }
    }

    // MARK: Shared by the kinds

    static func same(_ a: String, _ b: String) -> Bool { a.trimmed.localizedCaseInsensitiveCompare(b.trimmed) == .orderedSame }

    /// A day, or the text for the note and a word about why.
    static func day(_ sheet: PasteSheet, _ row: PastedTable.Row, _ field: PasteField, last: CalendarDay? = nil) -> (day: CalendarDay?, note: String?, notice: Notice?) {
        let text = sheet.line(row, field) ?? ""
        let note = sheet.labeled(row, field)
        switch sheet.day(row, field) {
        case .none: return (nil, nil, nil)
        case .day(let day, _) where last.map({ day > $0 }) ?? false: return (nil, note, .notYet(text))
        case .day(let day, let hasMore): return (day, hasMore ? note : nil, nil)
        case .unclear: return (nil, note, .dayOpen(text))
        case .text: return (nil, note, .notADay(text))
        }
    }

    /// The name and the amount of a row. A strength written into the name counts if there is no other.
    static func nameAndAmount(_ sheet: PasteSheet, _ row: PastedTable.Row) -> (name: String?, amount: PastedAmount, note: String?) {
        let name = sheet.line(row, .name)
        let amount = sheet.amount(row)
        guard amount == .none, sheet.answers[row.id]?[.name] == nil, let name,
            let split = PastedAmount.split(name: name, units: sheet.units(row))
        else { return (name, amount, nil) }
        return (split.name, split.amount, split.note)
    }

    static func need(_ amount: PastedAmount) -> Need? {
        switch amount {
        case .none: .amount
        case .read(let number, _, _): number > 0 ? nil : .notPositive
        case .noUnit(let number): .unit(number)
        case .percent(let number): .percent(number)
        case .unclear(let text): .unclear(text)
        }
    }

    /// Skipped if the person said so. If they said nothing, `usually` decides.
    static func isSkipped(_ sheet: PasteSheet, _ row: Int, usually: Bool, canAdd: Bool = true) -> Bool {
        !canAdd || sheet.skips[row] ?? usually
    }
}
