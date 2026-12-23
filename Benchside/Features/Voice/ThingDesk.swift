/// Passes each request to the feature that owns the thing. To the voice code, all features
/// together look like one.
@MainActor final class ThingDesk: ThingHandler {
    private let handlers: [any ThingHandler]
    /// Whose plan was read back. The yes goes to the same one.
    private var owner: (request: ThingRequest, handler: any ThingHandler)?

    init(_ handlers: [any ThingHandler]) { self.handlers = handlers }

    struct NoOwner: Error {}

    var kinds: Set<ThingRequest.Kind> { handlers.reduce(into: []) { $0.formUnion($1.kinds) } }
    var names: [String] { handlers.flatMap(\.names) }

    func plan(_ request: ThingRequest) -> ThingPlan? {
        owner = nil
        for handler in handlers where request.kind.map(handler.kinds.contains) ?? true {
            guard let plan = handler.plan(request) else { continue }
            owner = (request, handler)
            return plan
        }
        return nil
    }

    func carryOut(_ request: ThingRequest) throws -> ThingOutcome {
        guard let owner, owner.request == request else { throw NoOwner() }
        return try owner.handler.carryOut(request)
    }

    func carryOut(_ command: RunCommand) -> ThingOutcome? {
        handlers.lazy.compactMap { $0.carryOut(command) }.first
    }
}
