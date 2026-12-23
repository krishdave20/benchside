import Foundation

extension LabHandler {
    func lowItem(_ request: ThingRequest) -> Decision? {
        let list = lab.lowList
        if request.action == .find, request.name == nil {
            guard !list.items.isEmpty else { return answer { _ in Copy.text("low.empty") } }
            return answer { _ in Copy.text("low.answer", list.names) }
        }
        guard let said = request.name?.nilIfBlank else {
            return Decision(plan: .missing(.name, question: Copy.text("low.ask")))
        }
        // A bottle is written on the list the way its label says it. Two names are two bottles, so
        // then the words stay as they were said.
        let bottles = shelf.items.filter { lexicon.isSameName($0.name, said) }
        let labels = Set(bottles.map(\.name))
        let name = labels.count == 1 ? labels.first ?? said : said
        let there = list.item(name) ?? list.item(said) ?? list.items.first { lexicon.isSameName($0.name, said) }
        switch request.action {
        case .make:
            if let there { return refused(Copy.text("low.already", there.name)) }
            return ready({ _ in Copy.text("low.confirm", name) }) { [self] in
                guard let item = lab.runningLow(name, on: today(), from: bottles.count == 1 ? bottles.first : nil) else { throw ShelfHandler.Changed() }
                return done(Copy.text("low.added", name), isSaved: lab.low.notice != .notSaved) { [self] in lab.low.remove(item.id) }
            }
        case .remove:
            guard let there else { return refused(Copy.text("low.unknown", said)) }
            return ready({ _ in Copy.text("low.confirm.remove", there.name) }) { [self] in
                lab.low.remove(there.id)
                return done(Copy.text("low.removed", there.name), isSaved: lab.low.notice != .notSaved) { [self] in lab.low.put(there) }
            }
        case .find:
            // Only the list is known, not what is in the drawer.
            return answer { _ in there.map { Copy.text("low.already", $0.name) } ?? Copy.text("low.unknown", said) }
        case .change, .open, .start, .end: return nil
        }
    }
}
