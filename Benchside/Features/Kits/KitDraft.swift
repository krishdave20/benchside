import Foundation

/// A kit that is being typed in. No views, so tests reach it.
struct KitDraft: Equatable, Identifiable {
    enum Problem: String, Error, CaseIterable { case noName }

    var name = ""
    var setup: [ReagentKit.Setup] = []
    /// What is being written, before it is on the list.
    var line = ""
    var day = CalendarDay.today
    /// Never filled in for the person.
    var expires: CalendarDay?
    /// One thing on each line.
    var contents = ""
    var note = ""
    var place = Place()
    let id: UUID
    let isNew: Bool

    init() {
        id = UUID()
        isNew = true
    }

    init(_ kit: ReagentKit) {
        id = kit.id
        isNew = false
        name = kit.name
        setup = kit.setup
        expires = kit.expires
        contents = kit.contents?.joined(separator: "\n") ?? ""
        note = kit.note ?? ""
        place = kit.place
    }

    mutating func addLine() {
        guard let text = line.nilIfBlank else { return }
        setup = (setup + [ReagentKit.Setup(text: text, day: day)]).inOrder
        line = ""
        day = .today
    }

    /// A line still in the field is saved too, because it was meant to be.
    func kit() throws -> ReagentKit {
        guard let name = name.nilIfBlank else { throw Problem.noName }
        var draft = self
        draft.addLine()
        let setup = draft.setup.compactMap { line in
            line.text.nilIfBlank.map { ReagentKit.Setup(id: line.id, text: $0, day: line.day) }
        }
        // A list from somewhere else can be pasted in here with its bullets.
        let contents = PastedTable.words(contents)
        return ReagentKit(
            id: id, name: name, setup: setup.inOrder, expires: expires, contents: contents.isEmpty ? nil : contents, note: note.nilIfBlank,
            location: place.location, spot: place.location == nil ? nil : place.spot)
    }
}

/// Words for a kit.
struct KitText {
    /// Needed to name a location, as for a bottle.
    var places = LocationList()

    func line(_ setup: ReagentKit.Setup, spoken: Bool = false) -> String {
        "\(setup.text), \(StockText().day(setup.day, spoken: spoken))"
    }

    /// "Miniprep: Ethanol added, Dec 3, 2026; RNase added, Dec 4, 2026"
    func label(_ kit: ReagentKit, spoken: Bool = false) -> String {
        let details = details(kit, spoken: spoken)
        return details.isEmpty ? Copy.text("kit.nothing", kit.name) : "\(kit.name): \(details.joined(separator: "; "))"
    }

    /// Where it is, what was done, the expiry date, what is in it and the note.
    func details(_ kit: ReagentKit, spoken: Bool = false) -> [String] {
        [places.label(kit.place)].compactMap(\.self) + kit.setup.map { line($0, spoken: spoken) }
            + [kit.expires.map { StockText().expiry($0, spoken: spoken) }, kit.contents?.joined(separator: ", "), kit.note].compactMap(\.self)
    }
}
