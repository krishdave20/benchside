import Foundation
import Testing

@testable import Benchside

/// Always the same numbers, so a test cannot fail by chance.
private struct Dice: RandomNumberGenerator {
    var state: UInt64
    mutating func next() -> UInt64 {
        state &+= 0x9E37_79B9_7F4A_7C15
        var z = state
        z = (z ^ (z >> 30)) &* 0xBF58_476D_1CE4_E5B9
        z = (z ^ (z >> 27)) &* 0x94D0_49BB_1331_11EB
        return z ^ (z >> 31)
    }
}

@MainActor @Suite struct ExtrasTests {
    private let defaults: UserDefaults
    init() throws { defaults = try #require(UserDefaults(suiteName: UUID().uuidString)) }

    @Test func everythingIsOffAtFirst() {
        let extras = Extras(defaults: defaults)
        #expect(FunExtra.allCases.allSatisfy { !extras.isOn($0) })
        #expect(extras.shown(in: .fun).isEmpty)
        #expect(!extras.wasAsked)
    }

    @Test func switchesAreKeptAndSoIsWhatWasSaved() {
        let extras = Extras(defaults: defaults)
        extras[.fun] = true
        extras[FunExtra.bingo] = false
        extras.dropTip()
        let session = UUID()
        extras.toggleStamp(session)
        extras.bingo.tap(4)
        extras.markAsked()
        #expect(!extras.isOn(.bingo) && extras.isOn(.diary))

        extras[.fun] = false
        let later = Extras(defaults: defaults)
        #expect(later.shown(in: .fun).isEmpty)
        #expect(later.tips == 1 && later.stamped == [session] && later.bingo == extras.bingo && later.wasAsked)
        // What was turned off inside the bundle is still off when the bundle comes back.
        later[.fun] = true
        #expect(later.shown(in: .fun) == FunExtra.allCases.filter { $0 != .bingo })
    }

    @Test func aDamagedCardIsReplaced() {
        defaults.set(Data(#"{"squares":[1,1,99],"marked":[]}"#.utf8), forKey: "extras.bingo")
        #expect(Extras(defaults: defaults).bingo.isUsable)
    }

    @Test func friendsNeverLeave() {
        let extras = Extras(defaults: defaults)
        extras.meet([.tube, .plate])
        extras.meet([.tube])
        #expect(Extras(defaults: defaults).friends == [.tube, .plate])
    }

    @Test func savedNamesStay() {
        #expect(FunExtra.allCases.map(\.rawValue) == ["diary", "weather", "friends", "bingo", "game", "tips", "excuses", "stamp", "sendOff"])
        #expect(LabwareFriend.allCases.map(\.rawValue) == ["tube", "pipette", "timer", "clipboard", "centrifuge", "plate", "bottle"])
        #expect(ExtraBundle.allCases.map(\.rawValue) == ["fun"])
    }
}

@Suite struct FunTests {
    private let calendar = Calendar(identifier: .gregorian)
    private let noon = Date(timeIntervalSinceReferenceDate: 800_000_000)

    @Test func everythingHasWords() {
        var keys = FunExtra.allCases.flatMap { ["fun.\($0.rawValue)", "fun.\($0.rawValue).detail"] }
        keys += ExtraBundle.allCases.flatMap { ["extras.\($0.rawValue)", "extras.\($0.rawValue).body"] }
        keys += (1...LabWeather.count).map { "fun.weather.line.\($0)" } + (1...BingoCard.squareCount).map { "fun.bingo.\($0)" }
        keys += (1...Excuse.count).flatMap { ["fun.excuse.who.\($0)", "fun.excuse.did.\($0)", "fun.excuse.why.\($0)"] }
        keys += DiaryDay.Kind.allCases.flatMap { kind in (1...DiaryDay.lines).map { "meet.diary.\(kind.rawValue).\($0)" } }
        keys += LabwareFriend.allCases.flatMap { friend in
            ["fun.friend.\(friend.rawValue)"] + (1...LabwareFriend.lines).map { "meet.friend.\(friend.rawValue).\($0)" }
        }
        for key in keys { #expect(Copy.lookup(key) != nil, "\(key)") }
    }

    @Test func theWeatherLastsADayAndEveryLineComesUp() throws {
        let morning = calendar.startOfDay(for: noon)
        #expect(LabWeather.line(on: morning, calendar: calendar) == LabWeather.line(on: morning.addingTimeInterval(60 * 60 * 20), calendar: calendar))
        let lines = try (0..<LabWeather.count).map { day in
            LabWeather.line(on: try #require(calendar.date(byAdding: .day, value: day, to: noon)), calendar: calendar)
        }
        #expect(Set(lines) == Set(1...LabWeather.count))
    }

    @Test func anExcuseIsNeverTheSameTwiceInARow() {
        var dice = Dice(state: 1)
        var last: Excuse?
        for _ in 0..<500 {
            let next = Excuse.new(after: last, using: &dice)
            #expect(next != last)
            last = next
        }
    }

    @Test func theDiaryCountsOneDay() {
        func note(_ text: String, _ date: Date) -> LogEntry { LogEntry(.note(Note(text)), at: date) }
        func timer(_ kind: TimerEvent.Kind) -> LogEntry { LogEntry(.timer(TimerEvent(timer: UUID(), name: nil, kind: kind)), at: noon) }
        let yesterday = noon.addingTimeInterval(-60 * 60 * 24)
        let day = DiaryDay(
            [note("a", noon), note("b", noon), note("c", yesterday), timer(.finished), timer(.stopped)], on: noon, calendar: calendar)
        #expect(day.counts == [.notes: 2, .timers: 1])
        #expect(day.most?.kind == .notes && day.most?.count == 2)
        #expect(DiaryDay([], on: noon, calendar: calendar).most == nil)
        #expect((1...DiaryDay.lines).contains(day.line(calendar: calendar)))
    }

    @Test func threeInARowWins() {
        var dice = Dice(state: 7)
        var card = BingoCard(using: &dice)
        #expect(card.isUsable && !card.hasBingo)
        card.tap(0); card.tap(4)
        #expect(!card.hasBingo)
        card.tap(8)
        #expect(card.winning == [0, 4, 8])
        card.tap(4)
        #expect(!card.hasBingo)
        card.tap(40)
        #expect(card.marked == [0, 8])
        for line in [[2, 4, 6], [0, 1, 2], [2, 5, 8]] {
            var other = BingoCard(using: &dice)
            line.forEach { other.tap($0) }
            #expect(other.winning == Set(line))
        }
    }

    @Test func aRotorBalancesWhenThePullsCancel() {
        for tubes: Set<Int> in [[], [0, 6], [1, 5, 9], [0, 3, 6, 9], [0, 6, 1, 5, 9]] { #expect(RotorPuzzle.isBalanced(tubes)) }
        for tubes: Set<Int> in [[0], [0, 5], [0, 1], [0, 4, 6], [0, 1, 2, 3]] { #expect(!RotorPuzzle.isBalanced(tubes)) }
    }

    /// Tries every way to fill the holes, so no round can be impossible.
    @Test(arguments: 0..<RotorPuzzle.rounds) func everyRoundHasAnAnswer(round: Int) {
        var dice = Dice(state: UInt64(round) + 11)
        for _ in 0..<40 {
            let puzzle = RotorPuzzle(round: round, using: &dice)
            #expect(!puzzle.isSolved && puzzle.left > 0)
            let open = (0..<RotorPuzzle.holes).filter { !puzzle.fixed.contains($0) }
            func solves(_ now: RotorPuzzle, from start: Int) -> Bool {
                if now.left == 0 { return now.isSolved }
                return open.indices.dropFirst(start).contains { index in
                    var next = now
                    next.tap(open[index])
                    return solves(next, from: index + 1)
                }
            }
            #expect(solves(puzzle, from: 0))
        }
    }

    @Test func onlyYourOwnTubesMove() {
        var puzzle = RotorPuzzle(fixed: [0, 1, 7], toPlace: 1)
        puzzle.tap(0)
        #expect(puzzle.placed.isEmpty)
        puzzle.tap(3); puzzle.tap(4)
        #expect(puzzle.placed == [3], "There was only one to put in.")
        puzzle.tap(3); puzzle.tap(6)
        #expect(puzzle.isSolved)
        puzzle.tap(6)
        #expect(puzzle.isSolved, "A solved rotor stays solved.")
    }

    @Test func friendsComeOutForWhatHappened() {
        #expect(LabwareFriend.outNow(entries: [], hasEndedSession: false, hasStock: false) == [.tube])
        let note = LogEntry(.note(Note("a")), at: noon)
        #expect(LabwareFriend.outNow(entries: [note], hasEndedSession: true, hasStock: true) == [.tube, .plate, .centrifuge, .bottle])
    }
}
