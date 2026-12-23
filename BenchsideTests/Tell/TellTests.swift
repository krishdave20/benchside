import Foundation
import Testing

@testable import Benchside

struct ShakeRuleTests {
    private let clear = ShakeRule(isOn: true, isAllowedByPhone: true, isCovered: false, hasWriting: false, isAsking: false)

    @Test func opensOnlyWhenNothingIsInTheWay() {
        #expect(clear.opens)
        let blocks: [WritableKeyPath<ShakeRule, Bool>] = [\.isCovered, \.hasWriting, \.isAsking]
        for block in blocks {
            var rule = clear
            rule[keyPath: block] = true
            #expect(!rule.opens)
        }
    }

    @Test func eitherSwitchTurnsItOff() {
        var rule = clear
        rule.isOn = false
        #expect(!rule.opens)
        rule = clear
        rule.isAllowedByPhone = false
        #expect(!rule.opens)
    }
}

struct ReportTests {
    @Test func theTextIsTheWordsAndTheVersionsAndNothingElse() {
        let report = Report(words: "  The timer stopped\nat 3 min \n", version: "0.1.10", build: "412", system: "iOS 18.1")
        #expect(report.text == "The timer stopped\nat 3 min\n\nErlen 0.1.10 (412), iOS 18.1")
        #expect(!report.isEmpty)
    }

    @Test func whatIsMissingIsLeftOut() {
        #expect(Report(words: "Hm", version: "0.1.10", system: "iOS 18.1").text == "Hm\n\nErlen 0.1.10, iOS 18.1")
        #expect(Report(words: "Hm", system: "iOS 18.1").text == "Hm\n\nErlen, iOS 18.1")
        #expect(Report(words: " \n", system: "iOS 18.1").isEmpty)
    }
}

@MainActor struct UndoDeskTests {
    @Test func offersTheNewestAndThenTheOneBefore() {
        let desk = UndoDesk()
        let (first, second) = (UUID(), UUID())
        var undone: [String] = []
        desk.show("Kan deleted", from: first) { undone.append("Kan") }
        desk.show("Note deleted", from: second) { undone.append("note") }
        #expect(desk.last?.words == "Note deleted")
        desk.undoLast()
        #expect(undone == ["note"])
        #expect(desk.last?.words == "Kan deleted")
        desk.undoLast()
        desk.undoLast()
        #expect(undone == ["note", "Kan"], "Nothing is undone twice.")
        #expect(desk.last == nil)
    }

    @Test func aBarHasOneOfferAndTakesItAway() {
        let desk = UndoDesk()
        let bar = UUID()
        desk.show("Kan deleted", from: bar) {}
        desk.show("Amp deleted", from: bar) {}
        desk.withdraw(from: UUID())
        #expect(desk.last?.words == "Amp deleted")
        desk.withdraw(from: bar)
        #expect(desk.last == nil)
    }

    @Test func timeStandsStillWhileItIsHeld() async {
        let desk = UndoDesk()
        desk.isHeld = true
        var isOver = false
        let wait = Task {
            await desk.waitWhileHeld()
            isOver = true
        }
        try? await Task.sleep(for: .seconds(0.5))
        #expect(!isOver)
        desk.isHeld = false
        await wait.value
        #expect(isOver)
    }
}
