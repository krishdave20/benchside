import Foundation
import Testing

@testable import Benchside

@Suite struct SavedProtocolTests {
    private func saved(_ name: String, notes: String = "", steps: [String] = []) throws -> SavedProtocol {
        SavedProtocol(
            bench: try BenchProtocol(
                ProtocolContent(name: name, notes: notes, steps: steps.map { ProtocolStep(name: $0) })))
    }

    @Test func searchLooksInTheNameNotesAndSteps() throws {
        let item = try saved("Example one", notes: "For the café", steps: ["Mix gently", "Spin"])
        for search in ["", "  ", "EXAMPLE", "cafe", "spin", "spin example", "gent"] {
            #expect(item.matches(search), "\(search)")
        }
        #expect(!item.matches("example two"))
    }

    @Test func namesSortTheWayPeopleCount() throws {
        let items = [try saved("Part 10"), try saved("part 2"), try saved("Another")]
        #expect(items.byName.map(\.content.name) == ["Another", "part 2", "Part 10"])
    }

    @Test func aCopyGetsANameNobodyHas() throws {
        let format = { (count: Int) in count == 1 ? "A copy" : "A copy \(count)" }
        #expect([try saved("A")].freeName(format) == "A copy")
        #expect([try saved("A"), try saved("a copy"), try saved("A copy 2")].freeName(format) == "A copy 3")
    }

    @Test func aStarIsNotANewVersion() throws {
        var item = try saved("Example")
        item.isFavorite = true
        #expect(item.bench.version == 1)
        #expect(try JSONDecoder().decode(SavedProtocol.self, from: JSONEncoder().encode(item)) == item)
    }

    @Test func aStepNeedsAPossibleTemperatureAndSpeed() {
        #expect(ProtocolStep(name: "A", temperature: Temperature(-300, .celsius)).problem == .badTemperature)
        #expect(ProtocolStep(name: "A", speed: .rpm(RotationalSpeed(0, .rpm))).problem == .badSpeed)
        #expect(ProtocolStep(name: "A", temperature: Temperature(-20, .celsius)).problem == nil)
    }
}
