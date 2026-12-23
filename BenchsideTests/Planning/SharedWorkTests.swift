import Foundation
import Testing

@testable import Benchside

@Suite struct SharedWorkTests {
    private let tea = UUID()
    private let toast = UUID()

    private func find(_ first: [Material], _ second: [Material], steps: ([String], [String]) = ([], [])) -> [SharedWork] {
        SharedWork.find(in: [
            .init(id: tea, materials: first, steps: steps.0), .init(id: toast, materials: second, steps: steps.1),
        ])
    }

    @Test func oneNameInTwoProtocolsIsShared() {
        let milk = Material(name: "Oat  milk", amount: .volume(Volume(10, .milliliters)))
        let more = Material(name: "oat milk ", amount: .volume(Volume(30, .milliliters)))
        let shared = find([milk, Material(name: "Tea")], [more])
        #expect(shared.count == 1)
        // Both amounts stay as they were written.
        #expect(shared.first?.uses.map(\.material) == [milk, more])
    }

    @Test func twiceInOneProtocolIsNotShared() {
        #expect(find([Material(name: "Milk"), Material(name: "Milk")], []).isEmpty)
        #expect(find([], [], steps: (["Stir", "Stir"], [])).isEmpty)
    }

    @Test func stepsAreMatchedToo() {
        let shared = find([], [], steps: (["Boil water", "Stir", "Stir"], ["boil water", "Slice"]))
        #expect(shared.map(\.name) == ["Boil water"])
        #expect(shared.first?.kind == .step)
    }
}
