import Foundation
import Testing

@testable import Benchside

@Suite struct BenchProtocolTests {
    private typealias F = ProtocolFixtures

    @Test func aNewProtocolIsVersionOne() throws {
        #expect(try F.saved().version == 1)
    }

    @Test func eachEditAddsOneToTheVersion() throws {
        var saved = try F.saved()
        try saved.edit { $0.name = "Renamed" }
        try saved.edit {
            $0.steps[0].timer = F.minutes(5)
            $0.steps.swapAt(1, 2)
        }
        #expect(saved.version == 3)
        #expect(saved.content.steps.map(\.name) == ["Step A", "Step C", "Step B"])
    }

    @Test func anEditThatChangesNothingKeepsTheVersion() throws {
        var saved = try F.saved()
        let changed = try saved.edit { $0.name = "Example" }
        #expect(!changed)
        #expect(saved.version == 1)
    }

    @Test func aRefusedEditLeavesTheProtocolAlone() throws {
        var saved = try F.saved()
        let before = saved
        #expect(throws: ProtocolContent.Problem.stepWithoutName(step: 2)) {
            try saved.edit {
                $0.name = "Other"
                $0.steps[1].name = "  "
            }
        }
        #expect(saved == before)
    }

    @Test func contentIsChecked() {
        var content = F.content()
        content.name = " \n"
        #expect(throws: ProtocolContent.Problem.noName) { try BenchProtocol(content) }

        content = F.content()
        content.steps[2].timer = F.minutes(0)
        #expect(throws: ProtocolContent.Problem.badTimer(step: 3, .badDuration)) { try BenchProtocol(content) }

        content = F.content()
        content.steps.append(content.steps[0])
        #expect(throws: ProtocolContent.Problem.repeatedStep(step: 4)) { try BenchProtocol(content) }

        content = F.content()
        content.materials = [Material(name: "")]
        #expect(throws: ProtocolContent.Problem.materialWithoutName(material: 1)) { try BenchProtocol(content) }
    }

    @Test(arguments: [
        RecordedValue.volume(Volume(0, .liters)), .mass(Mass(-1, .grams)), .volume(Volume(.nan, .liters)),
        .temperature(Temperature(4, .celsius)), .ratio(2),
    ])
    func aMaterialAmountMustBeAPositiveAmount(amount: RecordedValue) {
        var content = F.content()
        content.materials = [Material(name: "Material A", amount: amount)]
        #expect(throws: ProtocolContent.Problem.badAmount(material: 1)) { try BenchProtocol(content) }
    }

    @Test func aMassIsNotAConcentration() {
        var content = F.content()
        content.materials = [Material(name: "Material A", concentration: .mass(Mass(1, .grams)))]
        #expect(throws: ProtocolContent.Problem.badConcentration(material: 1)) { try BenchProtocol(content) }
    }

    @Test func aDraftCanHaveNoSteps() throws {
        #expect(try F.saved([]).content.steps.isEmpty)
    }

    @Test func aCopyIsItsOwnProtocol() throws {
        var saved = try F.saved()
        try saved.edit { $0.notes = "Note" }
        let copy = try saved.copy(named: "Copy")
        #expect(copy.id != saved.id)
        #expect(copy.version == 1)
        #expect(copy.content.name == "Copy")
        #expect(copy.content.steps == saved.content.steps)
    }

    @Test func survivesEncoding() throws {
        var saved = try F.saved()
        try saved.edit {
            $0.steps[0].timer = F.minutes(5)
            $0.materials = [
                Material(
                    name: "Material A", amount: .volume(Volume(5, .milliliters)),
                    concentration: .foldConcentration(FoldConcentration(10, .fold)))
            ]
        }
        let decoded = try JSONDecoder().decode(BenchProtocol.self, from: JSONEncoder().encode(saved))
        #expect(decoded == saved)
    }
}
