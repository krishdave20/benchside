import Foundation
import Testing

@testable import Benchside

@Suite struct WaitTests {
    private func wait(_ minutes: Double, _ count: Int = 1) -> StepWait { StepWait(time: TimeSpan(minutes, .minutes), count: count) }

    @Test func waitsComeBackFromTheProgram() throws {
        for waits in [[wait(5)], [wait(1), wait(5)], [wait(5, 3)], [wait(1), wait(5, 3), wait(2)]] {
            let program = try #require(TimerProgram.waits(waits))
            #expect(program.waits == waits)
            #expect(try JSONDecoder().decode(TimerProgram.self, from: JSONEncoder().encode(program)) == program)
        }
        #expect(TimerProgram.waits([]) == nil)
        #expect(TimerProgram.waits([wait(5)]) == .single(TimeSpan(5, .minutes)))
        #expect(TimerProgram.waits([wait(5), wait(5)])?.waits == [wait(5, 2)])
    }

    @Test func otherProgramsAreLeftAlone() {
        let part = TimerProgram.Step(duration: TimeSpan(5, .minutes))
        let warm = TimerProgram.Step(temperature: Temperature(20, .celsius), duration: TimeSpan(5, .minutes))
        #expect(TimerProgram(stages: [.init(steps: [part], repeats: 3)]).waits == nil)
        #expect(TimerProgram(stages: [.init(steps: [part, part], repeats: 1)]).waits == nil)
        #expect(TimerProgram(stages: [.init(steps: [warm], repeats: 1)]).waits == nil)
        #expect(TimerProgram(stages: [.init(steps: [part, .init()], repeats: 1)]).waits == nil)
        #expect(TimerProgram(stages: []).waits == nil)
    }

    /// The next wait never starts by itself.
    @Test func aRunHoldsBetweenWaits() throws {
        let program = try #require(TimerProgram.waits([wait(1), wait(5)]))
        var run = try TimerRun(program: program, start: ProtocolFixtures.start)
        #expect(run.phase(at: ProtocolFixtures.at(30)) == .running)
        #expect(run.phase(at: ProtocolFixtures.at(3600)) == .holding)
        #expect(run.nextWait(at: ProtocolFixtures.at(30)) == nil)
        #expect(run.nextWait(at: ProtocolFixtures.at(3600)) == wait(5))
        #expect(run.waitPlace(at: ProtocolFixtures.at(3600))?.number == 1)
        run.skip(at: ProtocolFixtures.at(3600))
        #expect(run.waitPlace(at: ProtocolFixtures.at(3600))?.number == 2)
        #expect(run.waitPlace(at: ProtocolFixtures.at(3600))?.count == 2)
        #expect(run.timeLeftInStep(at: ProtocolFixtures.at(3600)) == TimeSpan(5, .minutes))
        #expect(run.phase(at: ProtocolFixtures.at(3901)) == .finished)
        #expect(run.waitPlace(at: ProtocolFixtures.at(3901)) == nil)
    }

    @Test func aFileKeepsTheWaits() throws {
        let content = ProtocolContent(name: "Example", steps: [ProtocolStep(name: "Mix", timer: .waits([wait(1), wait(5, 2)]))])
        let back = try ProtocolFile.read(ProtocolFile.write(BenchProtocol(content)))
        #expect(back.content.steps[0].timer?.waits == [wait(1), wait(5, 2)])
    }
}
