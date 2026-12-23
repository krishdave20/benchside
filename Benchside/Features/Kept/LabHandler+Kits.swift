import Foundation

extension LabHandler {
    private var kitText: KitText { KitText(places: book?.list ?? LocationList()) }

    func kit(_ request: ThingRequest) -> Decision? {
        guard let name = request.name?.nilIfBlank else {
            return Decision(plan: .missing(.name, question: Copy.text("kit.ask.name")))
        }
        let kits = request.picked[.name].map { id in lab.kits[id].map { [$0] } ?? [] } ?? lab.kits.items.filter { $0.isCalled(name) }
        guard kits.count <= 1 else {
            let choices = kits.map {
                ThingRequest.Choice(id: $0.id, label: kitText.label($0), spoken: kitText.label($0, spoken: true))
            }
            return Decision(plan: .which(.name, choices))
        }
        switch request.action {
        case .make:
            // A second box of the same kit is normal, so this never refuses a name twice.
            return add(ReagentKit(name: Self.title(name)))
        case .change:
            guard case .words(let words)? = request.details[.text], let what = words.nilIfBlank else { return nil }
            if case .days? = request.details[.madeOn] {
                return Decision(plan: .missing(.madeOn, question: Copy.text("kit.ask.day")))
            }
            var day = today()
            if case .day(let said)? = request.details[.madeOn] { day = said }
            let line = words == LabRules.opened
                ? Copy.text("kit.opened") : Copy.text("kit.added", what.prefix(1).uppercased() + what.dropFirst())
            // Not saved yet: the read-back says that a new kit would be made.
            guard let old = kits.first else { return add(ReagentKit(name: Self.title(name)).adding(line, on: day)) }
            return change(old, to: old.adding(line, on: day))
        case .find:
            guard let kit = kits.first else { return refused(Copy.text("kit.unknown", name)) }
            guard case .words(let what)? = request.details[.text] else { return answer { kitText.label(kit, spoken: $0) } }
            // Only what somebody wrote down. The first "Ethanol added" says nothing about being opened.
            let lines = kit.setup.filter { Self.isAbout(what, $0.text) }
            return answer { spoken in
                let all = kitText.label(kit, spoken: spoken)
                guard lines.isEmpty else {
                    return "\(kit.name): \(lines.map { kitText.line($0, spoken: spoken) }.joined(separator: "; "))"
                }
                return kit.setup.isEmpty ? all : "\(Copy.text("kit.noDay")) \(all)"
            }
        case .remove:
            guard let kit = kits.first else { return refused(Copy.text("kit.unknown", name)) }
            return ready({ Copy.text("kept.delete", kitText.label(kit, spoken: $0)) }) { [self] in
                lab.kits.remove(kit.id)
                return finished(Copy.text("pipette.deleted", kit.name)) { [self] in
                    if let book { book.putBack(kit, in: lab.kits) } else { lab.kits.put(kit) }
                }
            }
        case .open, .start, .end: return nil
        }
    }

    private func add(_ kit: ReagentKit) -> Decision {
        ready({ Copy.text("kit.make", kitText.label(kit, spoken: $0)) }) { [self] in
            lab.kits.put(kit)
            return finished(Copy.text("kept.added", kitText.label(kit))) { [self] in lab.kits.remove(kit.id) }
        }
    }

    private func change(_ old: ReagentKit, to new: ReagentKit) -> Decision {
        let line = new.setup.first { new in !old.setup.contains { $0.id == new.id } }
        func words(_ spoken: Bool) -> String {
            Copy.text("kit.note", old.name, line.map { kitText.line($0, spoken: spoken) } ?? "")
        }
        return ready(words) { [self] in
            guard let line, var now = lab.kits[old.id] else { throw ShelfHandler.Changed() }
            now.setup = (now.setup + [line]).inOrder
            lab.kits.put(now)
            return finished(Copy.text("kept.added", words(false))) { [self] in
                guard var kit = lab.kits[old.id] else { return }
                kit.setup.removeAll { $0.id == line.id }
                lab.kits.put(kit)
            }
        }
    }

    private func finished(_ words: String, undo: @escaping @MainActor () -> Void) -> ThingOutcome {
        done(words, isSaved: lab.kits.notice != .notSaved, undo: undo)
    }

    /// Every word that was said is on the line, so "ethanol" finds "Ethanol added".
    private static func isAbout(_ said: String, _ line: String) -> Bool {
        let words = Set(Tokenizer.tokens(in: line).map(\.word))
        return Tokenizer.tokens(in: said).allSatisfy { words.contains($0.word) }
    }

    /// "miniprep" is written "Miniprep". Capitals somebody already has stay.
    static func title(_ name: String) -> String { name.prefix(1).uppercased() + name.dropFirst() }
}
