import CoreGraphics

/// Something on the shelf, or on the hook beside him, that can be picked up.
enum BenchThing: Hashable {
    case gear(FlaskOutfit), dropper(FlaskLiquid)

    static let onShelf = [BenchThing.gear(.goggles), .gear(.partyHat)] + FlaskLiquid.allCases.map { .dropper($0) }
    /// The coat hangs up, because a seventh thing on the shelf would be too small to tap.
    static let all = onShelf + [.gear(.labCoat)]
}

/// Where everything is on Erlen's bench. Only sums, so it can be tested without a screen.
struct BenchLayout: Equatable {
    let width: CGFloat

    static let flask = CGSize(width: 100 * scale, height: 120 * scale)
    static let scale: CGFloat = 1.6
    /// Room for the hat, which stands above the drawing of the flask.
    static let headroom: CGFloat = 70
    /// The top of the bench, just inside the foot of the flask.
    static let benchTop = headroom + 114.5 * scale
    static let benchHeight: CGFloat = 24
    static let shelfTop = benchTop + benchHeight + 92
    static let height = shelfTop + 14

    var flaskFrame: CGRect {
        CGRect(origin: CGPoint(x: (width - Self.flask.width) / 2, y: Self.headroom), size: Self.flask)
    }

    // MARK: The shelf

    /// Things stand closer together on a wide screen than the screen would allow.
    private var slotWidth: CGFloat { min(width, 420) / CGFloat(BenchThing.onShelf.count) }

    /// On the wall to his left.
    var hook: CGRect { CGRect(x: max(0, flaskFrame.minX - 92), y: Self.benchTop - 130, width: 56, height: 80) }

    func slot(_ thing: BenchThing) -> CGRect {
        if thing == .gear(.labCoat) { return hook }
        let index = CGFloat(BenchThing.onShelf.firstIndex(of: thing) ?? 0)
        let left = (width - slotWidth * CGFloat(BenchThing.onShelf.count)) / 2
        return CGRect(x: left + index * slotWidth, y: Self.shelfTop - 80, width: slotWidth, height: 92)
    }

    /// How much smaller something to wear is drawn on the shelf than on Erlen.
    func shelfScale(_ gear: FlaskOutfit) -> CGFloat {
        let size = CGSize(width: gear.box.width * Self.scale, height: gear.box.height * Self.scale)
        return min(1, (slot(.gear(gear)).width - 6) / max(size.width, 1), 58 / max(size.height, 1))
    }

    func onShelf(_ gear: FlaskOutfit) -> CGPoint {
        if gear == .labCoat { return CGPoint(x: hook.midX, y: hook.midY) }
        let half = gear.box.height * Self.scale * shelfScale(gear) / 2
        return CGPoint(x: slot(.gear(gear)).midX, y: Self.shelfTop - half)
    }

    func dropperInBottle(_ liquid: FlaskLiquid) -> CGPoint {
        CGPoint(x: slot(.dropper(liquid)).midX, y: Self.shelfTop - 8 - Dropper.size.height / 2)
    }

    // MARK: On Erlen

    func worn(_ gear: FlaskOutfit) -> CGPoint {
        CGPoint(x: flaskFrame.minX + gear.box.midX * Self.scale, y: flaskFrame.minY + gear.box.midY * Self.scale)
    }

    func wornFrame(_ gear: FlaskOutfit) -> CGRect {
        let size = CGSize(width: gear.box.width * Self.scale, height: gear.box.height * Self.scale)
        let center = worn(gear)
        return CGRect(x: center.x - size.width / 2, y: center.y - size.height / 2, width: size.width, height: size.height)
    }

    /// The opening of his neck.
    var neck: CGPoint { CGPoint(x: flaskFrame.midX, y: flaskFrame.minY + 5 * Self.scale) }
    var liquidTop: CGFloat { flaskFrame.minY + 66 * Self.scale }
    var dropperOverNeck: CGPoint { CGPoint(x: neck.x, y: neck.y - 8 - Dropper.size.height / 2) }

    /// Close enough counts, because a finger covers the place it is aiming for.
    func snaps(_ gear: FlaskOutfit, at center: CGPoint) -> Bool {
        flaskFrame.union(wornFrame(gear)).insetBy(dx: -14, dy: -14).contains(center)
    }

    func isOverNeck(dropperAt center: CGPoint) -> Bool {
        abs(center.x - dropperOverNeck.x) < 34 && abs(center.y - dropperOverNeck.y) < 46
    }

    // MARK: Touch

    enum Target: Equatable { case thing(BenchThing), flask }

    /// What a drag that starts here picks up. Something worn is picked up from Erlen, not the shelf.
    func dragTarget(at point: CGPoint, wearing: FlaskOutfit) -> Target? {
        if wearing != .none, wornFrame(wearing).insetBy(dx: -6, dy: -6).contains(point) { return .thing(.gear(wearing)) }
        if let thing = BenchThing.all.first(where: { slot($0).contains(point) }) {
            return thing == .gear(wearing) ? nil : .thing(thing)
        }
        return flaskFrame.contains(point) ? .flask : nil
    }

    /// What a tap here means. A tap on Erlen is always a poke, goggles or not.
    func tapTarget(at point: CGPoint) -> Target? {
        if let thing = BenchThing.all.first(where: { slot($0).contains(point) }) { return .thing(thing) }
        return flaskFrame.insetBy(dx: 0, dy: -8).contains(point) ? .flask : nil
    }
}
