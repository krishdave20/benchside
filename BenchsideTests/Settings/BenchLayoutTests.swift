import SwiftUI
import Testing

@testable import Benchside

/// The narrowest iPhone, a usual one and an iPad, without the margins.
@Suite struct BenchLayoutTests {
    static let widths: [CGFloat] = [280, 335, 390, 780]

    @Test(arguments: widths) func thingsStandApartOnTheShelf(width: CGFloat) {
        let layout = BenchLayout(width: width)
        let onShelf = BenchThing.onShelf.map(layout.slot)
        for (left, right) in zip(onShelf, onShelf.dropFirst()) { #expect(left.maxX <= right.minX + 0.01) }
        #expect(onShelf.allSatisfy { !$0.intersects(layout.hook) })
        let slots = BenchThing.all.map(layout.slot)
        #expect(slots.allSatisfy { $0.minX >= -0.01 && $0.maxX <= width + 0.01 })
        // Apple's smallest size for something to tap.
        #expect(slots.allSatisfy { $0.width >= 44 && $0.height >= 44 })
        #expect(slots.allSatisfy { !$0.intersects(layout.flaskFrame) })
    }

    @Test(arguments: widths) func thingsSnapOnErlenAndNotOnTheShelf(width: CGFloat) {
        let layout = BenchLayout(width: width)
        for gear in [FlaskOutfit.goggles, .partyHat, .labCoat] {
            #expect(layout.snaps(gear, at: layout.worn(gear)))
            #expect(!layout.snaps(gear, at: layout.onShelf(gear)))
            #expect(layout.wornFrame(gear).minY >= 0)
        }
        for liquid in FlaskLiquid.allCases { #expect(!layout.isOverNeck(dropperAt: layout.dropperInBottle(liquid))) }
        #expect(layout.isOverNeck(dropperAt: layout.dropperOverNeck))
    }

    @Test func aDragPicksUpWhatItStartsOn() {
        let layout = BenchLayout(width: 335)
        let (face, shelf) = (layout.worn(.goggles), layout.onShelf(.goggles))
        #expect(layout.dragTarget(at: face, wearing: .none) == .flask)
        #expect(layout.dragTarget(at: face, wearing: .goggles) == .thing(.gear(.goggles)))
        #expect(layout.dragTarget(at: shelf, wearing: .none) == .thing(.gear(.goggles)))
        // Its place on the shelf is empty while he wears it, but a tap there takes it off.
        #expect(layout.dragTarget(at: shelf, wearing: .goggles) == nil)
        #expect(layout.tapTarget(at: shelf) == .thing(.gear(.goggles)))
        #expect(layout.tapTarget(at: face) == .flask)
        #expect(layout.dragTarget(at: CGPoint(x: 2, y: 100), wearing: .none) == nil)
    }

    @Test @MainActor func aMissGoesBackAndADropPoursOnce() {
        let (layout, play) = (BenchLayout(width: 335), BenchPlay())
        #expect(play.pickUp(.thing(.gear(.goggles)), wearing: .none))
        _ = play.drag(CGSize(width: 0, height: -10), in: layout)
        #expect(play.letGo(in: layout)?.isOnErlen == false)
        #expect(play.place(of: .goggles, isWorn: false, in: layout).kind == .shelf)

        #expect(play.pickUp(.thing(.dropper(.gfp)), wearing: .none))
        let (from, to) = (layout.dropperInBottle(.gfp), layout.dropperOverNeck)
        let there = CGSize(width: to.x - from.x, height: to.y - from.y)
        #expect(play.drag(there, in: layout) == .gfp)
        #expect(play.drag(there, in: layout) == nil)
        #expect(play.letGo(in: layout) == nil)
        #expect(!play.isDropperOut)
    }

    @Test @MainActor func aColorOnItsWayIsNotLost() {
        let play = BenchPlay()
        play.pour(.lbBroth, flies: true, over: .blue) {}
        #expect(play.stop() == .lbBroth)
        #expect(play.stop() == nil)
    }

    @Test func liquidSettlesLevel() {
        let start = Date(timeIntervalSinceReferenceDate: 0)
        var stir = Stir(lean: 15)
        #expect(stir.slope(at: start) < 0)
        stir.releasedAt = start
        #expect(stir.slope(at: start.addingTimeInterval(3)) == 0)
        stir.pouredAt = start
        #expect(stir.spread(at: start) == 0)
        #expect(stir.spread(at: start.addingTimeInterval(2)) == 1)
        #expect(Stir().slope(at: start) == 0)
    }
}
