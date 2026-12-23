import Foundation
import Lexicon
import Testing

@testable import Benchside

/// Requests about bottles and locations, in the words people use.
@Suite struct ThingRulesTests {
    typealias Fields = [ThingRequest.Field: ThingRequest.Detail]
    let parser: IntentParser
    /// A Wednesday.
    private static let today = CalendarDay(year: 2026, month: 12, day: 23)!

    init() throws { parser = IntentParser(lexicon: try LabLexicon.bundled(), today: { Self.today }, firstWeekday: 1) }

    private func request(_ said: String) -> ThingRequest? {
        if case .thing(let request) = parser.parse(said).intent { request } else { nil }
    }

    private static func label(_ number: Double, _ unit: LabelConcentration.Unit) -> ThingRequest.Detail {
        .concentration(try! LabelConcentration(number, unit))
    }

    @Test(arguments: [
        ("add a bottle of 50 mg/mL kan", "kan", [.concentration: label(50, .milligramsPerMilliliter)]),
        ("I just made a new bottle of kan, fifty milligrams per mil, in the freezer door", "kan",
         [.concentration: label(50, .milligramsPerMilliliter), .location: .words("freezer door")]),
        ("I made 100 millimolar IPTG yesterday", "IPTG",
         [.concentration: label(100, .millimolar), .madeOn: .day(today.adding(-1))]),
        ("save a stock of amp at 5000 µg/mL in box A", "amp",
         [.concentration: label(5000, .microgramsPerMilliliter), .location: .words("box A")]),
        ("add a bottle of 10 percent SDS", "SDS", [.concentration: .percent(10)]),
        ("add a bottle of 10% w/v SDS", "SDS", [.concentration: label(10, .percentWeightVolume)]),
        ("hey Erlen can you add a bottle of kan", "kan", [:]),
    ] as [(String, String, Fields)])
    func addsABottle(said: String, name: String, details: Fields) {
        #expect(request(said) == ThingRequest(action: .make, kind: .stock, name: name, details: details))
    }

    @Test(arguments: [
        ("add box b in freezer 2", "Box B", [.location: .words("freezer 2")]),
        ("create a location called door shelf", "Door shelf", [:]),
        ("add a box", nil, [:]),
    ] as [(String, String?, Fields)])
    func addsALocation(said: String, name: String?, details: Fields) {
        #expect(request(said) == ThingRequest(action: .make, kind: .location, name: name, details: details))
    }

    @Test(arguments: [
        ("move the kan to box A", nil, "kan", [.location: .words("box A")]),
        ("put my kan bottle in the freezer door", .stock, "kan", [.location: .words("freezer door")]),
        ("change the kan to 25 mg/mL", nil, "kan", [.concentration: label(25, .milligramsPerMilliliter)]),
        ("change the kan from 50 mg/mL to 25 mg/mL", nil, "kan", [.concentration: label(25, .milligramsPerMilliliter)]),
        ("rename box a to box c", nil, "box a", [.newName: .words("Box C")]),
    ] as [(String, ThingRequest.Kind?, String, Fields)])
    func changes(said: String, kind: ThingRequest.Kind?, name: String, details: Fields) {
        #expect(request(said) == ThingRequest(action: .change, kind: kind, name: name, details: details))
    }

    @Test(arguments: [
        ("where's my kan", .find, nil, "kan", [:]),
        ("where did I put the loading dye", .find, nil, "loading dye", [:]),
        ("do we have any amp in box A", .find, nil, "amp", [.location: .words("box A")]),
        ("what's in box A", .find, .location, "box A", [:]),
        ("what's in the freezer?", .find, .location, "freezer", [:]),
        ("what did I make on Monday", .find, .stock, nil, [.madeOn: .day(today.adding(-2))]),
        ("what did I make last week", .find, .stock, nil, [.madeOn: .days(today.adding(-10)...today.adding(-4))]),
        ("delete the kan bottle", .remove, .stock, "kan", [:]),
        ("throw out box A", .remove, nil, "box A", [:]),
        ("show me the kan bottle", .open, .stock, "kan", [:]),
    ] as [(String, ThingRequest.Action, ThingRequest.Kind?, String?, Fields)])
    func findsAndDeletes(
        said: String, action: ThingRequest.Action, kind: ThingRequest.Kind?, name: String?, details: Fields
    ) {
        #expect(request(said) == ThingRequest(action: action, kind: kind, name: name, details: details))
    }

    /// Work at the bench and everything else the app does sound alike, and must not end up here.
    @Test(arguments: [
        "add 5 mL of the stock to the tube", "add 5 mM DTT", "add five minutes to the timer", "delete the timer",
        "make 50 mL of 1x TAE from 50x", "make a 50 mg/mL stock of kan in 10 mL", "find out how much amp I need",
        "move it to the freezer", "delete that", "open the miniprep protocol", "add a timer for ten minutes",
        "what is 5 mg/mL in molar", "put 5 microliters in each well", "change the media", "add one",
        "I made a mistake", "note that the kan is in box A", "don't delete the kan", "remove the supernatant from the tube",
    ])
    func leavesTheRestAlone(said: String) {
        #expect(request(said) == nil)
    }

    /// 5 µg/µL is the same strength as 5 mg/mL, but it is not what the label says.
    @Test(arguments: [
        ("5 µg/µL", label(5, .microgramsPerMicroliter)), ("5 g/L", label(5, .gramsPerLiter)), ("5 mg/mL", label(5, .milligramsPerMilliliter)),
        ("50 ng/µL", label(50, .nanogramsPerMicroliter)), ("50 µg/mL", label(50, .microgramsPerMilliliter)),
        ("fifty nanograms per microliter", label(50, .nanogramsPerMicroliter)), ("5 grams per liter", label(5, .gramsPerLiter)),
        ("5 mg/L", nil),
    ] as [(String, ThingRequest.Detail?)])
    func neverConvertsAUnit(said: String, detail: ThingRequest.Detail?) {
        #expect(request("add a bottle of \(said) BSA")?.details[.concentration] == detail)
    }

    @Test(arguments: [
        ("last month", "2026-11-01", "2026-11-30"), ("this month", "2026-12-01", "2026-12-23"), ("in October", "2026-10-01", "2026-10-31"),
        ("between Monday and Tuesday", "2026-12-21", "2026-12-22"), ("from Monday to Wednesday", "2026-12-21", "2026-12-23"),
        ("from December 1 to December 5", "2026-12-01", "2026-12-05"),
    ])
    func readsSeveralDays(said: String, first: String, last: String) throws {
        guard case .days(let days)? = parser.things.days.read(Tokenizer.tokens(in: said))?.detail else {
            Issue.record("\(said)")
            return
        }
        func text(_ day: CalendarDay) -> String { String(format: "%04d-%02d-%02d", day.year, day.month, day.day) }
        #expect(text(days.lowerBound) == first && text(days.upperBound) == last)
    }

    @Test func mayIsNotAlwaysAMonth() {
        #expect(parser.things.days.read(Tokenizer.tokens(in: "what may be in box a")) == nil)
    }

    @Test(arguments: [
        ("today", today), ("on Wednesday", today.adding(-7)), ("last Tuesday", today.adding(-1)),
        ("December 3rd", CalendarDay(year: 2026, month: 12, day: 3)!), ("the third of december", CalendarDay(year: 2026, month: 12, day: 3)!),
        ("December 30", CalendarDay(year: 2025, month: 12, day: 30)!), ("March 4 2024", CalendarDay(year: 2024, month: 3, day: 4)!),
    ])
    func readsDays(said: String, day: CalendarDay) {
        #expect(parser.things.days.read(Tokenizer.tokens(in: said))?.detail == .day(day))
    }

    @Test(arguments: [("the second one", 1), ("number one", 0), ("the first", 0), ("the fifty one", 0), ("fridge", 1), ("mg", nil), ("purple", nil), ("three", nil)])
    func picksOne(said: String, index: Int?) {
        let choices = ["Kan, 50 mg/mL, Freezer 2", "Kan, 10 mg/mL, Fridge"].map { ThingRequest.Choice(id: UUID(), label: $0) }
        #expect(ThingRules.pick(Tokenizer.tokens(in: said), from: choices) == index.map { choices[$0] })
    }
}
