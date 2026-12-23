import Foundation

/// "Do I have everything for the miniprep?" by voice. It only looks, and what it says comes from the
/// protocol and the saved bottles. "Not in My stocks" is all it knows about the rest.
@MainActor final class MaterialHandler: ThingHandler {
    let kinds: Set<ThingRequest.Kind> = [.materials]
    let names: [String] = []
    let materials: MaterialDesk
    /// The run in front of the person.
    var onScreen: () -> UUID? = { nil }
    /// More than this many are counted, since nobody remembers a longer list that is read out.
    private static let most = 6

    init(_ materials: MaterialDesk) { self.materials = materials }

    func plan(_ request: ThingRequest) -> ThingPlan? {
        guard request.kind == .materials else { return nil }
        let targets = targets(request)
        guard let target = targets.first else {
            return .refused(request.name.map { Copy.text("steps.unknown", $0) } ?? Copy.text("getout.said.which"))
        }
        guard targets.count == 1 else { return .which(.name, targets.map { .init(id: $0.id, label: $0.name) }) }
        return .ready(readBack: answer(request, target, false), spoken: answer(request, target, true), needsYes: false)
    }

    func carryOut(_ request: ThingRequest) throws -> ThingOutcome {
        let targets = targets(request)
        guard targets.count == 1, let target = targets.first else { throw ThingDesk.NoOwner() }
        return ThingOutcome(message: answer(request, target, false), spoken: answer(request, target, true))
    }

    // MARK: Which protocol

    private struct Target {
        let id: UUID
        let name: String
        let source: MaterialDesk.Source
    }

    /// The one that was named, or the one in front, or those under way.
    private func targets(_ request: ThingRequest) -> [Target] {
        let desk = materials.desk
        let running = desk.underWay.map { Target(id: $0.id, name: $0.name, source: .run($0.id)) }
        var found: [Target]
        if let name = request.name {
            let said = StepGuide.words(name)
            guard !said.isEmpty else { return [] }
            let taken = Set(desk.underWay.map(\.run.protocolID))
            let all = running + materials.library.items.byName.filter { !taken.contains($0.id) }
                .map { Target(id: $0.id, name: $0.content.name, source: .saved($0.id)) }
            let exact = all.filter { StepGuide.words($0.name) == said }
            found = exact.isEmpty ? all.filter { Set(said).isSubset(of: StepGuide.words($0.name)) } : exact
        } else if let shown = onScreen() {
            found = running.filter { $0.id == shown }
        } else {
            found = running
        }
        if let picked = request.picked[.name] { found = found.filter { $0.id == picked } }
        return found
    }

    // MARK: What is said

    private var text: MaterialText { MaterialText(materials: materials) }

    private func answer(_ request: ThingRequest, _ target: Target, _ spoken: Bool) -> String {
        let list = materials.list(target.source)
        if case .words(let name)? = request.details[.text] { return find(name, target, list, spoken) }
        guard !list.rows.isEmpty else { return Copy.text("getout.said.noList", target.name) }
        return request.action == .open ? getOut(target, list) : have(target, list, spoken)
    }

    private func have(_ target: Target, _ list: GetOutList, _ spoken: Bool) -> String {
        let missing = list.rows.filter { $0.fits.isEmpty && $0.bottle == nil }
        let all = list.rows.count
        let first = missing.isEmpty
            ? Copy.text("getout.said.all", target.name)
            : missing.count == all ? Copy.text("getout.said.noneSaved", target.name)
            : Copy.text("getout.said.some", String(all - missing.count), String(all), names(missing.map(\.material.name)))
        // With several bottles, nobody has said yet which one it will be.
        let warned = list.rows.compactMap(\.bottle).flatMap { stock in text.warnings(stock, spoken: spoken).map { "\(stock.name): \($0)." } }
        return ([first] + warned).joined(separator: " ")
    }

    private func getOut(_ target: Target, _ list: GetOutList) -> String {
        let parts = list.groups.compactMap { group -> String? in
            // The ones that are ticked are out already.
            let things = group.rows.filter { !materials.isTicked($0.material, target.source) }.map { row in
                guard case .place(let root) = group.kind, let bottle = row.bottle, let place = text.place(bottle, inside: root)
                else { return row.material.name }
                return Copy.text("getout.said.in", row.material.name, place)
            }
            return things.isEmpty ? nil : "\(text.title(group.kind, hasBottles: list.hasBottles)): \(names(things))."
        }
        return parts.isEmpty ? Copy.text("getout.said.allOut") : parts.joined(separator: " ")
    }

    private func find(_ said: String, _ target: Target, _ list: GetOutList, _ spoken: Bool) -> String {
        let words = Set(StepGuide.words(said))
        let same = list.rows.filter { $0.material.name.trimmed.localizedCaseInsensitiveCompare(said) == .orderedSame }
        let rows = same.isEmpty ? list.rows.filter { !words.isEmpty && words.isSubset(of: StepGuide.words($0.material.name)) } : same
        guard !rows.isEmpty else { return Copy.text("getout.said.notListed", said, target.name) }
        return rows.map { row in
            if let bottle = row.bottle { return "\(row.material.name): \(text.line(bottle, spoken: spoken))." }
            if row.fits.isEmpty { return Copy.text("getout.said.notSaved", row.material.name) }
            return "\(row.material.name): " + row.fits.prefix(Self.most).map { text.line($0, spoken: spoken) }.joined(separator: "; ") + "."
        }.joined(separator: " ")
    }

    private func names(_ all: [String]) -> String {
        let rest = all.count - Self.most
        return (all.prefix(Self.most) + (rest > 0 ? [Copy.text("kept.more", String(rest))] : [])).joined(separator: "; ")
    }
}
