import Foundation
import Testing

@testable import Benchside

@Suite struct ProtocolFileTests {
    private typealias F = ProtocolFixtures

    private func read(_ text: String) throws -> ProtocolContent {
        try ProtocolFile.read(Data(text.utf8)).content
    }

    /// A file with one step, whose fields are given.
    private func file(step: String = #""name": "Step A""#, extra: String = "") -> String {
        #"{"format": "erlen-protocol", "formatVersion": 1, "name": "Example", \#(extra) "steps": [{\#(step)}]}"#
    }

    private func error(_ text: String) -> ProtocolFile.ReadError? {
        do {
            _ = try read(text)
            return nil
        } catch {
            return error as? ProtocolFile.ReadError
        }
    }

    /// IDs are new on import, so compare everything else.
    private func plain(_ content: ProtocolContent) -> [String] {
        [content.name, content.notes]
            + content.materials.map { "\($0.name)|\(String(describing: $0.amount))|\(String(describing: $0.concentration))|\($0.notes)" }
            + content.steps.map { "\($0.name)|\($0.notes)|\(String(describing: $0.timer))|\(String(describing: $0.temperature))|\(String(describing: $0.speed))" }
    }

    private let full = ProtocolContent(
        name: "Example \"one\"", notes: "Line one\nLine two",
        materials: [
            Material(
                name: "Material A", amount: .volume(Volume(5, .microliters)),
                concentration: .molarConcentration(MolarConcentration(0.3, .millimolar)), notes: "Cold"),
            Material(name: "Material B", amount: .mass(Mass(1.5, .grams))),
            Material(name: "Material C", concentration: .percentVolumeVolume(PercentVolumeVolume(7, .percent))),
        ],
        steps: [
            ProtocolStep(name: "Step A", notes: "Wait", timer: .single(TimeSpan(5, .minutes))),
            ProtocolStep(name: "Step B", temperature: Temperature(-20, .celsius), speed: .force(CentrifugalForce(500, .timesGravity))),
            ProtocolStep(name: "Step B2", speed: .rpm(RotationalSpeed(1200, .rpm))),
            ProtocolStep(
                name: "Step C",
                timer: TimerProgram(stages: [
                    .init(
                        steps: [
                            .init(name: "Part 1", temperature: Temperature(-20, .celsius), duration: TimeSpan(90, .seconds)),
                            .init(duration: TimeSpan(1, .hours)),
                        ], repeats: 3),
                    .init(steps: [.init(temperature: Temperature(4, .celsius))], repeats: 1),
                ])),
        ])

    @Test func whatIsWrittenReadsBackTheSame() throws {
        let saved = try BenchProtocol(full)
        let back = try ProtocolFile.read(ProtocolFile.write(saved))
        #expect(plain(back.content) == plain(full))
        #expect(back.version == 1)
        #expect(back.id != saved.id)
    }

    @Test func theFileIsReadable() throws {
        let text = String(decoding: try ProtocolFile.write(BenchProtocol(full)), as: UTF8.self)
        for part in [#""amount" : "5 µL""#, #""concentration" : "0.3 mM""#, #""timer" : "5 min""#, #""time" : "hold""#] {
            #expect(text.contains(part), "missing \(part) in \(text)")
        }
    }

    @Test func theDocumentedExampleReads() throws {
        let content = try read(ProtocolFileExample.text)
        #expect(content.steps.count == 3)
        #expect(content.steps[0].timer == F.minutes(5))
        #expect(content.steps[2].timer?.stages.first?.repeats == 3)
        #expect(content.steps[2].timer?.stages.last?.steps.first?.duration == nil)
        #expect(content.materials[0].amount == .volume(Volume(5, .milliliters)))
    }

    // MARK: Errors

    @Test func notAProtocolFile() {
        #expect(error("hello")?.problem == .notJSON)
        #expect(error("")?.problem == .notJSON)
        #expect(error("[]")?.problem == .wrongKind(expected: .object))
        #expect(error(#"{"name": "Example"}"#) == .init(place: "format", problem: .missing))
        #expect(
            error(#"{"format": "other", "formatVersion": 1}"#) == .init(place: "format", problem: .notAProtocolFile))
        #expect(
            error(#"{"format": "erlen-protocol", "formatVersion": 3, "new": 1}"#)
                == .init(place: "formatVersion", problem: .newerFormat(3)))
        #expect(
            error(#"{"format": "erlen-protocol", "formatVersion": 0}"#)
                == .init(place: "formatVersion", problem: .badNumber("0")))
    }

    @Test(arguments: [
        (#""name": "Step A", "timer": "5""#, "step 1, timer", ProtocolFile.Problem.noUnit("5")),
        (#""name": "Step A", "timer": "5 m""#, "step 1, timer", .unclearUnit("m")),
        (#""name": "Step A", "timer": "5 M""#, "step 1, timer", .wrongUnit("M")),
        (#""name": "Step A", "timer": "5 mL""#, "step 1, timer", .wrongUnit("mL")),
        (#""name": "Step A", "timer": "five min""#, "step 1, timer", .badNumber("five")),
        (#""name": "Step A", "timer": "1,5 min""#, "step 1, timer", .badNumber("1,5")),
        (#""name": "Step A", "timer": "nan min""#, "step 1, timer", .badNumber("nan")),
        (#""name": "Step A", "timer": "0x10 min""#, "step 1, timer", .badNumber("0x10")),
        (#""name": "Step A", "timer": "1e999 min""#, "step 1, timer", .badNumber("1e999")),
        (#""name": "Step A", "timer": "0 min""#, "step 1, timer", .badTimer(.badDuration)),
        (#""name": "Step A", "timer": 5"#, "step 1, timer", .wrongKind(expected: .textOrObject)),
        (#""name": "Step A", "tmer": "5 min""#, "step 1, tmer", .unknownField),
        (#""name": "Step A", "speed": "500 g""#, "step 1, speed", .wrongUnit("g")),
        (#""name": "Step A", "speed": "0 rpm""#, "step 1, speed", .notPositive),
        (#""name": "Step A", "temperature": "-300 °C""#, "step 1, temperature", .tooCold),
        (#""name": " ""#, "step 1, name", .blank),
        (#""notes": "x""#, "step 1, name", .missing),
        (#""name": 4"#, "step 1, name", .wrongKind(expected: .text)),
    ])
    func stepErrorsSayWhere(step: String, place: String, problem: ProtocolFile.Problem) {
        #expect(error(file(step: step)) == .init(place: place, problem: problem))
    }

    @Test(arguments: [
        (#"{"steps": [{"time": "5 min"}]}"#, "step 1, timer, stage 1, repeats", ProtocolFile.Problem.missing),
        (#"{"repeats": 1.5, "steps": []}"#, "step 1, timer, stage 1, repeats", .wrongKind(expected: .wholeNumber)),
        (#"{"repeats": 1, "steps": [{}]}"#, "step 1, timer, stage 1, step 1, time", .missing),
        (
            #"{"repeats": 1, "steps": [{"time": "5 min", "temperature": "4 F"}]}"#,
            "step 1, timer, stage 1, step 1, temperature", .unclearUnit("F")
        ),
        (#"{"repeats": 0, "steps": [{"time": "5 min"}]}"#, "step 1, timer", .badTimer(.badRepeats)),
        (#"{"repeats": 1, "steps": []}"#, "step 1, timer", .badTimer(.noSteps)),
    ])
    func timerErrorsSayWhere(stage: String, place: String, problem: ProtocolFile.Problem) {
        let text = file(step: #""name": "Step A", "timer": {"stages": [\#(stage)]}"#)
        #expect(error(text) == .init(place: place, problem: problem))
    }

    @Test(arguments: [
        (#""amount": "5 %""#, "amount", ProtocolFile.Problem.unclearUnit("%")),
        (#""amount": "5 mM""#, "amount", .wrongUnit("mM")),
        (#""amount": "-5 mL""#, "amount", .notPositive),
        (#""concentration": "5 mL""#, "concentration", .wrongUnit("mL")),
        (#""concentration": "5 units/mL""#, "concentration", .unclearUnit("units/mL")),
    ])
    func materialErrorsSayWhere(field: String, name: String, problem: ProtocolFile.Problem) {
        let text = file(extra: #""materials": [{"name": "Material A", \#(field)}],"#)
        #expect(error(text) == .init(place: "material 1, \(name)", problem: problem))
    }

    @Test func aFieldGivenTwiceIsNotReadAsEither() {
        let text = file(step: #""name": "Step A", "timer": "5 min", "timer": "50 min""#)
        #expect(error(text) == .init(problem: .givenTwice(field: "timer")))
    }

    @Test func theSameFieldInTwoStepsIsFine() throws {
        let text = file(step: #""name": "A: \"{", "notes": "name", "timer": "5 min"}, {"name": "B""#)
        #expect(try read(text).steps.map(\.name) == ["A: \"{", "B"])
    }

    // MARK: Units

    @Test(arguments: [
        ("5 mL", RecordedValue.volume(Volume(5, .milliliters))), ("5 ml", .volume(Volume(5, .milliliters))),
        ("5 uL", .volume(Volume(5, .microliters))), ("5 \u{03BC}L", .volume(Volume(5, .microliters))),
        ("5 µL", .volume(Volume(5, .microliters))), ("2.5e-1 mg", .mass(Mass(0.25, .milligrams))),
        ("5 ug", .mass(Mass(5, .micrograms))), ("3 pmol", .amount(Amount(3, .picomoles))),
        ("5 U", .enzymeActivity(EnzymeActivity(5, .units))),
    ])
    func amounts(text: String, expected: RecordedValue) throws {
        let content = try read(file(extra: #""materials": [{"name": "Material A", "amount": "\#(text)"}],"#))
        #expect(content.materials[0].amount == expected)
    }

    @Test(arguments: [
        ("5 M", RecordedValue.molarConcentration(MolarConcentration(5, .molar))),
        ("5 mM", .molarConcentration(MolarConcentration(5, .millimolar))),
        ("5 uM", .molarConcentration(MolarConcentration(5, .micromolar))),
        ("5 ug/mL", .massConcentration(MassConcentration(5, .microgramsPerMilliliter))),
        ("3 % w/v", .percentWeightVolume(PercentWeightVolume(3, .percent))),
        ("10 X", .foldConcentration(FoldConcentration(10, .fold))),
    ])
    func concentrations(text: String, expected: RecordedValue) throws {
        let content = try read(file(extra: #""materials": [{"name": "Material A", "concentration": "\#(text)"}],"#))
        #expect(content.materials[0].concentration == expected)
    }

    /// Every unit, with numbers that floating point cannot hold exactly.
    @Test(arguments: [0.1, 0.3, 1, 7.7, 33.333, 1e-7, 123_456_789.123])
    func quantitiesSurviveExactly(number: Double) throws {
        func check<Q: Quantity>(_: Q.Type) throws {
            for unit in Q.Unit.allCases {
                let quantity = Q(number, unit)
                #expect(try FileQuantity.read(FileQuantity.write(quantity), as: [Q.self]).baseValue == quantity.baseValue)
            }
        }
        for type in FileQuantity.amounts + FileQuantity.concentrations { try check(type) }
        try check(TimeSpan.self)
        try check(Temperature.self)
        try check(RotationalSpeed.self)
        try check(CentrifugalForce.self)
    }

    @Test(arguments: ["500 x g", "500 × g"]) func aForceCanBeTypedEitherWay(text: String) throws {
        let step = try read(file(step: "\"name\": \"Step A\", \"speed\": \"\(text)\"")).steps[0]
        #expect(step.speed == .force(CentrifugalForce(500, .timesGravity)))
    }

    @Test func noUnitSymbolMeansTwoThings() {
        func symbols<Q: Quantity>(_: Q.Type) -> [String] { Q.Unit.allCases.map(\.rawValue) }
        for types in [FileQuantity.amounts, FileQuantity.concentrations] {
            let all = types.flatMap { symbols($0) }
            #expect(Set(all).count == all.count)
        }
    }
}
