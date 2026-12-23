import Foundation
import Testing

@testable import Benchside

/// Made-up lines. None of them is from a protocol.
@Suite struct PreparationTests {
    private func kinds(_ text: String, notes: String = "", _ temperature: Double? = nil, speed: SpinSpeed? = nil) -> [Preparation.Kind] {
        PreparationFinder.find(in: step(text, notes: notes, temperature, speed: speed)).map(\.kind)
    }

    private func step(_ text: String, notes: String = "", _ temperature: Double? = nil, speed: SpinSpeed? = nil) -> ProtocolStep {
        ProtocolStep(name: text, notes: notes, temperature: temperature.map { Temperature($0, .celsius) }, speed: speed)
    }

    @Test(arguments: [
        ("Put the filler on ice", [Preparation.Kind.ice]), ("Label the tubes on ICE.", [.ice]), ("Use dry ice", [.ice]),
        ("Preheat the block", [.heat]), ("Pre-heat the block", [.heat]), ("Use the prewarmed filler", [.warmUp]),
        ("Let it warm up", [.warmUp]), ("Prechill the rack", [.chill]), ("Chill the rack", [.chill]), ("Add ice-cold filler", [.chill]),
        ("Thaw the filler", [.thaw]), ("Thaw the filler on ice", [.ice, .thaw]),
        ("Do not shake, and keep on ice", [.ice]), ("Take it off the ice, then put it back on ice", [.ice]),
    ])
    func wordsThatAskForSomething(_ text: String, _ expected: [Preparation.Kind]) { #expect(kinds(text) == expected) }

    @Test(arguments: [
        "Label the tubes", "Call the service desk", "Cut one slice", "Switch on the device", "Mix it twice", "Roll the dice",
        "Do not preheat the block", "Don't chill the rack", "Never thaw the filler", "Preheating is not needed", "Store without ice",
        "Remove from ice", "Take the tubes off ice", "Remove the ice", "One freeze-thaw cycle", "Two thaw cycles", "Reheat the soup",
    ])
    func wordsThatDoNot(_ text: String) { #expect(kinds(text).isEmpty) }

    @Test func aSavedTemperatureCounts() {
        #expect(kinds("Wait", 42) == [.heat])
        #expect(kinds("Wait", 4) == [.chill])
        #expect(kinds("Wait", 22).isEmpty)
        #expect(kinds("Do not preheat", 42).isEmpty)
        #expect(kinds("Preheat the block", 42) == [.heat])
        #expect(kinds("Keep on ice", 4) == [.ice])
        #expect(kinds("Spin, then keep on ice", 4, speed: .rpm(RotationalSpeed(100, .rpm))) == [.ice, .chill])
    }

    @Test func itKeepsTheWordsOfTheStep() {
        let found = PreparationFinder.find(in: step("Label 4.5 tubes. Preheat the heat block; wait", notes: "Thaw the filler."))
        #expect(found.map(\.thing) == ["heat block", nil])
        #expect(found.map(\.quote) == ["Preheat the heat block", "Thaw the filler"])
    }

    @Test func thePersonsListComesFirst() throws {
        var step = step("Keep on ice")
        #expect(step.toGetReady.map(\.kind) == [.ice])
        step.ready = []
        #expect(step.toGetReady.isEmpty)
        step.ready = [Preparation(kind: .other, own: "Book the machine")]
        #expect(try JSONDecoder().decode(ProtocolStep.self, from: JSONEncoder().encode(step)) == step)
        #expect(step.toGetReady.map(\.own) == ["Book the machine"])
    }

    @Test func aDraftKeepsTheList() {
        var draft = DraftStep("Keep on ice")
        #expect(draft.step.ready == nil && draft.step.toGetReady.count == 1)
        draft.ready = []
        #expect(draft.step.toGetReady.isEmpty)
    }

    // MARK: Looking ahead

    @Test func theLookAheadAddsUpWhatIsKnown() {
        let steps = [
            ProtocolStep(name: "Wait", timer: ProtocolFixtures.minutes(5)), ProtocolStep(name: "Keep on ice", timer: ProtocolFixtures.minutes(10)),
            ProtocolStep(name: "Label the tubes"), ProtocolStep(name: "Thaw the filler"),
            ProtocolStep(name: "Wait again", timer: .waits([StepWait(time: TimeSpan(1, .minutes), count: 2)])),
        ]
        let ahead = steps.readyAhead
        #expect(ahead.map(\.preparation.kind) == [.ice, .thaw])
        #expect(ahead.map(\.index) == [1, 3])
        #expect(ahead.map { $0.knownTime.value(in: .minutes) } == [5, 15])
        #expect(ahead.map(\.untimed) == [[], [steps[2].id]])
        // The last one is timed, but waits for a tap in the middle.
        #expect(steps.times.known.value(in: .minutes) == 17)
        #expect(steps.times.untimed == [steps[2].id, steps[3].id, steps[4].id])
        #expect([ProtocolStep]().readyAhead.isEmpty)
    }

    @Test func leadTimesStartTheSame() throws {
        let name = "ReadyLeads.\(UUID().uuidString)"
        let defaults = try #require(UserDefaults(suiteName: name))
        defer { defaults.removePersistentDomain(forName: name) }
        #expect(Set(Preparation.Kind.allCases.map(ReadyLeads.saved(in: defaults).seconds)) == [600])
        defaults.set(25, forKey: ReadyLeads.key(.heat))
        #expect(ReadyLeads.saved(in: defaults).seconds(.heat) == 1500)
        #expect(ReadyLeads.saved(in: defaults).seconds(.ice) == 600)
    }
}
