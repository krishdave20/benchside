import SwiftUI

/// Filling a plate and ticking off a master mix by voice. "Next" marks a well only if exactly that
/// well, with its sample and volume, was read out before. After a tap or a changed volume the words no
/// longer match, so the new ones are read out and nothing is marked.
@MainActor final class FillHandler: ThingHandler {
    typealias Target = FillState.Target

    let kinds: Set<ThingRequest.Kind> = [.plate]
    let names: [String] = []
    /// The protocols that are under way, to ask which one is meant.
    weak var steps: StepGuide?
    /// The page in front of the person.
    private(set) var inFront: Target?

    private struct Reading {
        let target: Target
        /// Nil once everything is in.
        let line: FillState.Line?
        let at: Date
    }
    private var read: Reading?
    /// The answer to "which one?", so that it is not asked again at every well.
    private var picked: Target?
    private let state: FillState
    private let now: () -> Date

    /// Longer ago than this, a well is read out again before it is marked.
    static let remembers: TimeInterval = 30 * 60
    static let commands: Set<RunCommand> = [.next, .back, .reopen, .skip, .whereWasI, .whatsNext, .readStep, .holdPlace]

    init(
        plates: ItemKeeper<PlateSheet>, mixes: ItemKeeper<MixSheet>, locale: Locale = .autoupdatingCurrent,
        now: @escaping () -> Date = { .now }
    ) {
        state = FillState(plates: plates, mixes: mixes, locale: locale)
        self.now = now
    }

    func appear(_ target: Target) { inFront = target }
    func disappear(_ target: Target) { if inFront == target { inFront = nil } }
    /// Another thing is in front now, so the next "next" is not about the one picked before.
    func forgetPick() { picked = nil }

    // MARK: Which one

    /// The page in front, or the one talked about, or the one left half done.
    var target: Target? {
        if let inFront, state.isOpen(inFront) { return inFront }
        let half = state.halfDone(at: now())
        guard let recent, state.isOpen(recent.target) else { return half?.target }
        if picked == recent.target { return picked }
        // A tap on another one since then counts for more.
        return half.map { $0.touched > recent.at ? $0.target : recent.target } ?? recent.target
    }

    /// No need to ask, even with a protocol under way.
    func isSettled(_ target: Target) -> Bool { inFront == target || picked == target && recent?.target == target }

    private var recent: Reading? { read.flatMap { now().timeIntervalSince($0.at) < Self.remembers ? $0 : nil } }

    // MARK: Doing it

    func carryOut(_ command: RunCommand, on target: Target) -> StepGuide.Result {
        switch command {
        case .next: return next(target)
        case .back, .reopen: return back(target)
        case .skip: return .said(readOut(target, after: Copy.text("fill.noSkip")))
        case .holdPlace: return .said(readOut(target, after: Copy.text("steps.held")))
        default: return .said(readOut(target))
        }
    }

    private func next(_ target: Target) -> StepGuide.Result {
        guard let line = state.next(target) else { return .said(readOut(target)) }
        guard let recent, recent.target == target, recent.line == line else {
            return .said(readOut(target, ending: Copy.text("fill.sayNext")))
        }
        guard state.mark(target, at: now()) else { return .said(.init(Copy.text("steps.failed"))) }
        return .said(readOut(target, after: Copy.text("plate.said.in", line.name))) { [self] in
            // A tap may have marked another one since.
            guard state.isLast(line, in: target), let done = state.back(target, at: now()) else { return .init(Copy.text("kept.changed")) }
            return readOut(target, after: done)
        }
    }

    private func back(_ target: Target) -> StepGuide.Result {
        // Hours later, nobody knows what the last tap was. So first it says where things stand.
        guard inFront == target || recent?.target == target else { return .said(readOut(target)) }
        return .said(readOut(target, after: state.back(target, at: now()) ?? Copy.text("kept.undoNothing")))
    }

    /// Says what is next, and remembers that it was said.
    private func readOut(_ target: Target, after opening: String? = nil, ending: String? = nil) -> Conversation.Reply {
        let line = state.next(target)
        // The title only where the page does not show it, and once is enough.
        let isKnown = inFront == target || recent?.target == target
        read = Reading(target: target, line: line, at: now())
        func words(_ line: String?) -> String {
            let place = line.map { isKnown ? Copy.text("plate.said.next", $0) : Copy.text("held.next", state.title(target), $0) + "." }
            return [opening, place ?? state.ending(target), line == nil ? nil : ending].compactMap(\.self).joined(separator: " ")
        }
        let warning = state.isNotSaved(target) ? Copy.text("protocol.notice.notSaved") : nil
        return .init(words(line?.screen), spoken: words(line?.spoken), warning: warning)
    }

    // MARK: "It's in", and "which one?"

    func plan(_ request: ThingRequest) -> ThingPlan? {
        if request == FillWords.isIn {
            // The steps of a protocol cover the plate, and "in" is not a word for a step.
            guard steps?.onScreen == nil, target != nil else { return .refused(Copy.text("fill.none")) }
            return .ready(readBack: "", needsYes: false)
        }
        guard request.action == FillWords.which.action, request.kind == .plate else { return nil }
        if let run = stepsRequest(request) { return steps?.plan(run) }
        guard let target else { return .refused(Copy.text("fill.none")) }
        if request.picked[.name] == target.id { return .ready(readBack: "", needsYes: false) }
        let title = state.title(target), line = state.next(target)
        let own = ThingRequest.Choice(
            id: target.id, label: [title, line?.screen].compactMap(\.self).joined(separator: ", "),
            spoken: [title, line?.spoken].compactMap(\.self).joined(separator: ", "))
        return .which(.name, [own] + (steps?.runChoices ?? []))
    }

    func carryOut(_ request: ThingRequest) throws -> ThingOutcome {
        if let run = stepsRequest(request), let steps { return try steps.carryOut(run) }
        guard let target else { throw ThingDesk.NoOwner() }
        if request == FillWords.isIn {
            guard case .said(let reply, let undo) = next(target) else { throw ThingDesk.NoOwner() }
            var outcome = ThingOutcome(message: reply.text, spoken: reply.spoken)
            if let undo {
                outcome.undo = { [self] in
                    _ = undo()
                    // Only "Taken back" is said here, so the well has to be read out again.
                    read = nil
                }
            }
            return outcome
        }
        guard request.picked[.name] == target.id else { throw ThingDesk.NoOwner() }
        let reply = readOut(target)
        picked = target
        return ThingOutcome(message: reply.text, spoken: reply.spoken)
    }

    /// The same request for the protocols, if the person picked one of those.
    private func stepsRequest(_ request: ThingRequest) -> ThingRequest? {
        guard request != FillWords.isIn, let id = request.picked[.name], steps?.runChoices.contains(where: { $0.id == id }) == true
        else { return nil }
        return ThingRequest(action: .open, kind: .savedProtocol, picked: [.name: id])
    }
}

extension View {
    /// Tells the voice that this plate or mix is in front.
    func filledByVoice(_ target: FillState.Target) -> some View { modifier(FilledByVoice(target: target)) }
}

private struct FilledByVoice: ViewModifier {
    let target: FillState.Target
    // Missing in previews.
    @Environment(StepGuide.self) private var guide: StepGuide?

    func body(content: Content) -> some View {
        content
            .onAppear { guide?.filling?.appear(target) }
            .onDisappear { guide?.filling?.disappear(target) }
    }
}
