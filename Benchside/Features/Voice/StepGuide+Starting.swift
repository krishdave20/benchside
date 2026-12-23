import Foundation

/// "Start my miniprep". Protocols answer the same questions as bottles do: which one, and is
/// this right.
extension StepGuide: ThingHandler {
    var kinds: Set<ThingRequest.Kind> { [.savedProtocol] }
    /// With the step in front of the person, unless its name is a whole sentence.
    var names: [String] {
        let step = shown?.run.current?.step.name
        return library.items.map(\.content.name) + [step].compactMap(\.self).filter { $0.split(separator: " ").count <= 4 }
    }

    func plan(_ request: ThingRequest) -> ThingPlan? {
        guard request.kind == .savedProtocol else { return nil }
        guard request.action == .start || request.action == .open else { return .refused(Copy.text("later.protocols")) }
        let found = matches(request)
        guard let target = found.first else {
            return .refused(request.name.map { Copy.text("steps.unknown", $0) } ?? Copy.text("steps.none"))
        }
        guard found.count == 1 else { return .which(.name, found.map(choice)) }
        // Two protocol screens cannot be open at once. Closing one keeps its place.
        if let onScreen, onScreen != target.run?.id, let item = desk[onScreen], !item.run.isEnded {
            return .refused(Copy.text("steps.closeFirst", item.name))
        }
        if target.run != nil { return .ready(readBack: target.name, needsYes: false) }
        guard let steps = target.saved?.content.steps.count, steps > 0 else {
            return .refused(Copy.text("steps.empty", target.name))
        }
        // A run cannot be thrown away again, so starting one waits for a yes.
        return .ready(readBack: Copy.text("steps.start", target.name, words.protocols.stepCount(steps)), needsYes: true)
    }

    func carryOut(_ request: ThingRequest) throws -> ThingOutcome {
        let found = matches(request)
        guard found.count == 1, let target = found.first else { throw ThingDesk.NoOwner() }
        guard let id = try target.run?.id ?? target.saved.map({ try desk.start($0) }), let item = desk[id] else {
            throw ThingDesk.NoOwner()
        }
        if onScreen != id { opening = id }
        let place = arrived(id)
        return ThingOutcome(message: "\(item.name). \(place.text)", spoken: "\(item.name). \(place.spoken)", offer: place.offer)
    }

    // MARK: Finding it

    /// A saved protocol, a run under way, or both.
    private struct Target {
        let saved: SavedProtocol?
        let run: FollowedRun?
        var name: String { run?.name ?? saved?.content.name ?? "" }
        var id: UUID { run?.id ?? saved?.id ?? UUID() }
    }

    private func matches(_ request: ThingRequest) -> [Target] {
        let running = desk.underWay.map { Target(saved: library[$0.run.protocolID], run: $0) }
        // Without a name it is about one that is under way.
        guard let name = request.name else { return picked(request, from: running) }
        let taken = Set(running.map { $0.run?.run.protocolID })
        let all = running + library.items.byName.filter { !taken.contains($0.id) }.map { Target(saved: $0, run: nil) }
        let said = Self.words(name)
        guard !said.isEmpty else { return [] }
        // The whole name wins, so "miniprep" is not confused with "Miniprep, low copy".
        let exact = all.filter { Self.words($0.name) == said }
        return picked(request, from: exact.isEmpty ? all.filter { Set(said).isSubset(of: Self.words($0.name)) } : exact)
    }

    private func picked(_ request: ThingRequest, from targets: [Target]) -> [Target] {
        guard let id = request.picked[.name] else { return targets }
        return targets.filter { $0.id == id }
    }

    /// Those under way, for "which one?".
    var runChoices: [ThingRequest.Choice] { desk.underWay.map { choice(Target(saved: nil, run: $0)) } }

    private func choice(_ target: Target) -> ThingRequest.Choice {
        let detail = target.run.map { RunText().place($0.run) }
            ?? words.protocols.stepCount(target.saved?.content.steps.count ?? 0)
        return .init(id: target.id, label: "\(target.name), \(detail)")
    }

    private static func words(_ name: String) -> [String] {
        let ignored: Set = ["the", "a", "an", "my", "protocol"]
        return Tokenizer.tokens(in: name).map(\.word).filter { !ignored.contains($0) }
    }
}
