import Foundation

/// Answers "do I have a protocol for ...". The person's own come first. A row of the guide has nothing
/// to run, so it is only ever said to be there without a version yet.
@MainActor final class GuideHandler: ThingHandler {
    let kinds: Set<ThingRequest.Kind> = [.savedProtocol]
    let names: [String] = []

    private let shelf: StarterShelf
    private let library: ItemKeeper<SavedProtocol>
    private static let mostRead = 3

    init(shelf: StarterShelf, library: ItemKeeper<SavedProtocol>) {
        self.shelf = shelf
        self.library = library
    }

    /// Nil for anything else about protocols, which `StepGuide` answers.
    func plan(_ request: ThingRequest) -> ThingPlan? {
        isMine(request) ? .ready(readBack: "", needsYes: false) : nil
    }

    func carryOut(_ request: ThingRequest) throws -> ThingOutcome {
        guard isMine(request), let name = request.name else { throw ThingDesk.NoOwner() }
        return ThingOutcome(message: answer(name))
    }

    private func isMine(_ request: ThingRequest) -> Bool {
        request.kind == .savedProtocol && request.action == .find && request.name != nil
    }

    private func answer(_ name: String) -> String {
        let said = Self.words(name)
        let listed = shelf.isGuideHidden ? [] : Self.best(shelf.guide.entries, for: said, name: \.name)
        // A linked one counts too, whatever the person called it.
        let linked = listed.compactMap(library.version)
        let named = Self.best(library.items.byName, for: said, name: \.content.name)
        let own = named + linked.filter { !named.contains($0) }
        if let first = own.first {
            guard own.count == 1 else { return Copy.text("guide.said.several", String(own.count), list(own.map(\.content.name))) }
            return Copy.text("guide.said.own", first.content.name, ProtocolText().stepCount(first.content.steps.count))
        }
        guard !listed.isEmpty else { return Copy.text("guide.said.none", name) }
        let key = listed.count == 1 ? "guide.said.listed" : "guide.said.listed.several"
        return Copy.text(key, list(listed.map(\.name)))
    }

    private func list(_ names: [String]) -> String {
        guard names.count > Self.mostRead else { return names.formatted(.list(type: .and)) }
        return (names.prefix(Self.mostRead) + [Copy.text("guide.said.more", String(names.count - Self.mostRead))])
            .formatted(.list(type: .and))
    }

    // MARK: Matching

    /// The whole name wins, so "PCR" is not every name with PCR in it.
    private static func best<Item>(_ items: [Item], for said: [String], name: KeyPath<Item, String>) -> [Item] {
        guard !said.isEmpty else { return [] }
        let exact = items.filter { words($0[keyPath: name]) == said }
        guard exact.isEmpty else { return exact }
        return items.filter { item in
            let own = words(item[keyPath: name])
            return said.allSatisfy { word in own.contains { isSame(word, $0) } }
        }
    }

    /// "Stain" and "staining" are one word here, and so are "miniprep" and "minipreps".
    private static func isSame(_ one: String, _ other: String) -> Bool {
        if one == other { return true }
        let (short, long) = one.count < other.count ? (one, other) : (other, one)
        return short.count >= 4 && long.hasPrefix(short) && ["s", "es", "ing", "ning"].contains(String(long.dropFirst(short.count)))
    }

    private static func words(_ name: String) -> [String] {
        let ignored: Set = ["the", "a", "an", "my", "our", "of", "for", "with", "by", "in", "and", "protocol", "protocols"]
        // "Kirby-Bauer" and "Kirby Bauer" are the same. So are "RT-qPCR" and "RT qPCR".
        return Tokenizer.tokens(in: name.replacing("-", with: " ")).filter { $0.kind != .symbol }.map(\.word)
            .filter { !ignored.contains($0) }
    }
}
