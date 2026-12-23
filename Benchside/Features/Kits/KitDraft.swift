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
        return ReagentKit(id: id, name: name, setup: setup.inOrder, expires: expires)
    }
}

/// Words for a kit.
struct KitText {
    func line(_ setup: ReagentKit.Setup, spoken: Bool = false) -> String {
        "\(setup.text), \(StockText().day(setup.day, spoken: spoken))"
    }

    /// "Miniprep: Ethanol added, Dec 3, 2026; RNase added, Dec 4, 2026"
    func label(_ kit: ReagentKit, spoken: Bool = false) -> String {
        let expiry = kit.expires.map { StockText().expiry($0, spoken: spoken) }
        guard !kit.setup.isEmpty || expiry != nil else { return Copy.text("kit.nothing", kit.name) }
        return "\(kit.name): \((kit.setup.map { line($0, spoken: spoken) } + [expiry].compactMap(\.self)).joined(separator: "; "))"
    }
}
