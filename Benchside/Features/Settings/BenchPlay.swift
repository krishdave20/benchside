import SwiftUI

/// What is going on at Erlen's bench right now: what is held, what is falling, how he leans. None of
/// it is saved. What he wears and holds is, by the scene.
@MainActor @Observable final class BenchPlay {
    static let fall: TimeInterval = 0.3

    var pokes = 0
    private(set) var stir = Stir()
    private(set) var lean = 0.0
    /// The liquid on its way in. It counts as chosen, even if the page closes before it lands.
    private(set) var pouring: FlaskLiquid?
    private(set) var isDropFalling = false

    private var held: BenchLayout.Target?
    private var wasWorn = false
    private var moved = CGSize.zero
    private var hasPoured = false
    /// The dropper that a tap sent over.
    private var flying: FlaskLiquid?
    @ObservationIgnored private var steps: Task<Void, Never>?
    @ObservationIgnored private var settling: Task<Void, Never>?

    // MARK: Places

    enum Kind { case shelf, worn, held }
    struct Place { let kind: Kind, center: CGPoint, scale: CGFloat }

    func isHolding(_ thing: BenchThing) -> Bool { held == .thing(thing) }

    var isDropperOut: Bool {
        if case .thing(.dropper) = held { return true }
        return flying != nil
    }

    func place(of gear: FlaskOutfit, isWorn: Bool, in layout: BenchLayout) -> Place {
        if isHolding(.gear(gear)) { return Place(kind: .held, center: heldCenter(gear, in: layout), scale: 1) }
        if isWorn { return Place(kind: .worn, center: layout.worn(gear), scale: 1) }
        return Place(kind: .shelf, center: layout.onShelf(gear), scale: layout.shelfScale(gear))
    }

    func center(of liquid: FlaskLiquid, in layout: BenchLayout) -> CGPoint {
        if flying == liquid { return layout.dropperOverNeck }
        let home = layout.dropperInBottle(liquid)
        return isHolding(.dropper(liquid)) ? home.moved(by: moved) : home
    }

    private func heldCenter(_ gear: FlaskOutfit, in layout: BenchLayout) -> CGPoint {
        (wasWorn ? layout.worn(gear) : layout.onShelf(gear)).moved(by: moved)
    }

    // MARK: Dragging

    func pickUp(_ target: BenchLayout.Target?, wearing: FlaskOutfit) -> Bool {
        guard let target else { return false }
        // A tapped dropper finishes first.
        if case .thing(.dropper) = target, flying != nil || pouring != nil { return false }
        held = target
        wasWorn = target == .thing(.gear(wearing))
        moved = .zero
        hasPoured = false
        if target == .flask { settling?.cancel() }
        return true
    }

    /// The liquid to pour, once, when its dropper comes over the neck.
    func drag(_ distance: CGSize, in layout: BenchLayout) -> FlaskLiquid? {
        moved = distance
        switch held {
        case .flask:
            lean = max(-17, min(17, distance.width / 6))
            stir = Stir(lean: lean)
        case .thing(.dropper(let liquid)) where !hasPoured && layout.isOverNeck(dropperAt: center(of: liquid, in: layout)):
            hasPoured = true
            return liquid
        default: break
        }
        return nil
    }

    /// What was dropped, if it is something to wear, and whether it landed on Erlen.
    func letGo(in layout: BenchLayout) -> (item: FlaskOutfit, isOnErlen: Bool)? {
        defer { held = nil }
        switch held {
        case .thing(.gear(let gear)): return (gear, layout.snaps(gear, at: heldCenter(gear, in: layout)))
        case .flask:
            settle(from: lean)
            return nil
        default: return nil
        }
    }

    // MARK: Liquid

    /// The same as a drag to one side and back, for VoiceOver.
    func swirlOnce() {
        withAnimation(.easeOut(duration: 0.2)) { lean = 14 } completion: { self.settle(from: 14) }
    }

    /// Lets the drop fall, then calls `lands`. A tap first sends the dropper over.
    func pour(_ liquid: FlaskLiquid, flies: Bool, over old: Color, lands: @escaping () -> Void) {
        steps?.cancel()
        pouring = liquid
        isDropFalling = false
        flying = flies ? liquid : nil
        steps = Task {
            if flies { try? await Task.sleep(for: .seconds(0.4)) }
            guard !Task.isCancelled else { return }
            isDropFalling = true
            try? await Task.sleep(for: .seconds(Self.fall))
            guard !Task.isCancelled else { return }
            isDropFalling = false
            pouring = nil
            flying = nil
            lands()
            settle(from: 5, mixing: old)
        }
    }

    /// Stops everything, and says which liquid was still on its way.
    func stop() -> FlaskLiquid? {
        steps?.cancel()
        settling?.cancel()
        defer { pouring = nil }
        (stir, lean, isDropFalling, flying, held) = (Stir(), 0, false, nil, nil)
        return pouring
    }

    private func settle(from start: Double, mixing old: Color? = nil) {
        stir = Stir(lean: start, releasedAt: .now, oldColor: old, pouredAt: old == nil ? nil : .now)
        withAnimation(.spring(duration: 0.5, bounce: 0.5)) { lean = 0 }
        settling?.cancel()
        settling = Task {
            try? await Task.sleep(for: .seconds(Stir.settles))
            if !Task.isCancelled { stir = Stir() }
        }
    }
}

private extension CGPoint {
    func moved(by distance: CGSize) -> CGPoint { CGPoint(x: x + distance.width, y: y + distance.height) }
}
