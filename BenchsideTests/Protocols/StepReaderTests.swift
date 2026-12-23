import Foundation
import Testing

@testable import Benchside

/// Made-up lines. The numbers mean nothing.
@Suite struct StepReaderTests {
    private func minutes(_ values: Double...) -> [TimeSpan] { values.map { TimeSpan($0, .minutes) } }
    private func celsius(_ values: Double...) -> [Temperature] { values.map { Temperature($0, .celsius) } }

    @Test(arguments: [
        ("Wait 5 min", 5.0), ("Wait 5min.", 5), ("Wait 5 Minutes", 5), ("Wait for 1.5 min", 1.5), ("Wait .5 min", 0.5),
        ("Rest 90 s", 1.5), ("Rest 30 sec, then mix", 0.5), ("Leave 2 h", 120), ("Leave 2 hrs", 120), ("Leave 1 day", 1440),
        ("Wait 1 h 30 min", 90), ("Wait 1h30min", 90), ("Wait 1h 30min", 90), ("Wait 2min30s", 2.5), ("spin it down for 5 minutes", 5), ("Wait 1 hour and 30 minutes", 90), ("Wait 2 min 30 s", 2.5),
        ("5-min wait", 5), ("Invert 10 times, then wait 5 min", 5), ("Wash with 1x buffer for 5 min", 5),
        ("Leave 5 min to settle", 5), ("Add 5 mL of 5 M solution, wait 7 min", 7),
        ("Spin 3 min, 50 x g", 3), ("Spin 3 min, 50x g", 3), ("Spin 3 min at 50 x g", 3),
    ] as [(String, Double)])
    func clearTimes(text: String, expected: Double) {
        #expect(StepReader.waits(in: text) == [.read(StepWait(time: TimeSpan(expected, .minutes)))])
    }

    @Test(arguments: [
        ("Wait 5-10 min", [5.0, 10]), ("Wait 5 to 10 min", [5, 10]), ("Wait 5–10 min", [5, 10]), ("Wait 5 ± 1 min", [5]),
        ("Mix every 5 min", [5]), ("Use within 5 min", [5]), ("Wait at least 5 min", [5]), ("Wait <5 min", [5]),
        ("Wash 5 min each", [5]), ("Wait 5 min or 10 min", [5, 10]), ("Wait 5 min to 10 min", [5, 10]), ("Wait 5 min or until clear", [5]),
        ("Wait 1,5 min", [1.5]), ("Wait 1,000 min", [1000, 1]), ("Wait 5 m", [5]), ("Wait 5'", [5]),
        ("Every 1 h 30 min, mix", [90]), ("Wait 5 min or overnight", [5]),
        ("Wait 1/2 min", []), ("Wait 1 000 min", []), ("Wait overnight", []), ("Leave O/N", []), ("Wait a few minutes", []),
        ("Wait five minutes", []), ("Wait half an hour", []), ("Wait for 10", []), ("Wait for 10, then mix", []),
        ("Wait for 1:30", []), ("Wait 0 min", []), ("Wait overnight (o/n)", []), ("Mix | Time (min): 5", [5]),
        ("Mix | Time (min): 5-10", []), ("Mix | Hold (h): 2", [120]), ("After the 5 min, mix", [5]), ("Wait 5 min. Repeat twice", [5]),
        ("Mix 5 min in total", [5]), ("20 cycles, 5 min", [5]), ("Incubate 5 min, 10x buffer", [5]),
    ] as [(String, [Double])])
    func unclearTimes(text: String, options: [Double]) {
        #expect(StepReader.waits(in: text) == [.unclear(options.map { StepWait(time: TimeSpan($0, .minutes)) })])
    }

    @Test(arguments: [
        "Mix well", "Add 5 mL", "Add 5 mM salt", "Add 5 M salt", "Load the 16S sample", "Anneal the 5' end", "Order 5'-ACGT-3'",
        "Take the second tube", "Label for 96 wells", "Dilute 1:30", "Take 5 mg", "Add 5 h2o tubes", "",
    ])
    func noTime(text: String) {
        #expect(StepReader.waits(in: text).isEmpty)
    }

    @Test(arguments: [
        ("Leave at 37 °C", 37.0), ("Leave at 37°C", 37), ("Leave at 37 C.", 37), ("Leave at 37C", 37), ("Leave at 37 ºC", 37),
        ("Leave at 37℃", 37), ("Leave at 37 degrees C", 37), ("Leave at 37 deg C", 37), ("Leave at 37 °Celsius", 37),
        ("Store at -20 °C", -20), ("Store at −20 °C", -20), ("-20 °C for 5 min", -20), ("Store at minus 20 °C", -20),
        ("Store (-20 °C)", -20), ("Warm to 0 °C", 0), ("Mix at 4 °C, spin at 4 °C", 4), ("Leave at 37.5 °C for 5 min", 37.5),
    ] as [(String, Double)])
    func clearTemperatures(text: String, expected: Double) {
        #expect(StepReader.temperature(in: text) == .read(Temperature(expected, .celsius)))
    }

    @Test(arguments: [
        ("Store at 2-8 °C", [2.0, 8]), ("Store at 2 to 8 °C", [2, 8]), ("Store at -20 to -80 °C", [-20, -80]),
        ("Leave at 37 °C, then 42 °C", [37, 42]), ("Leave at 37°", [37]), ("Tilt 45 degrees", [45]), ("Leave at 37 oC", [37]),
        ("Store at –20 °C", [-20, 20]), ("Store at - 20 °C", [-20, 20]), ("Store at-20 °C", [-20, 20]),
        ("Take tube 4 -20 °C", [4, 20, -20]), ("Heat to 37,5 °C", [37.5]), ("Heat 1 °C/min", [1]),
        ("Leave at 98 °F", []), ("Leave at 37", []), ("Leave at 37 for 5 min", []), ("Store at -300 °C", []),
    ] as [(String, [Double])])
    func unclearTemperatures(text: String, options: [Double]) {
        #expect(StepReader.temperature(in: text) == .unclear(options.map { Temperature($0, .celsius) }))
    }

    @Test(arguments: ["Leave on ice", "Leave at room temperature", "Cut the 5 C-terminal parts", "Add 5 mL", "Meet at 3 o'clock"])
    func noTemperature(text: String) {
        #expect(StepReader.temperature(in: text) == .none)
    }

    /// The dash may be the bullet or a minus sign.
    @Test func aBulletBeforeATemperatureIsNotTrusted() {
        #expect(StepReader.temperature(in: "20 °C overnight", follows: "-") == .unclear(celsius(-20, 20)))
        #expect(StepReader.temperature(in: "20 °C overnight", follows: "*") == .read(Temperature(20, .celsius)))
        #expect(StepReader.temperature(in: "Leave at 20 °C", follows: "-") == .read(Temperature(20, .celsius)))
    }

    private static func rpm(_ value: Double) -> SpinSpeed { .rpm(RotationalSpeed(value, .rpm)) }
    private static func force(_ value: Double) -> SpinSpeed { .force(CentrifugalForce(value, .timesGravity)) }

    @Test(arguments: [
        ("Spin at 500 x g", force(500)), ("Spin at 500 × g", force(500)), ("Spin at 500xg", force(500)),
        ("Spin at 500 rcf", force(500)), ("Spin at 12,000 x g for 5 min", force(12_000)), ("Shake at 200 rpm", rpm(200)),
        ("Shake at 200 RPM", rpm(200)), ("Spin 1,200 r.p.m.", rpm(1200)),
    ] as [(String, SpinSpeed)])
    func clearSpeeds(text: String, expected: SpinSpeed) {
        #expect(StepReader.speed(in: text) == .read(expected))
    }

    @Test(arguments: [
        ("Spin at 500 g", [force(500)]), ("Spin at 13k rpm", [rpm(13_000)]), ("Spin at 12.000 x g", [force(12_000), force(12)]),
        ("Spin at 500-600 x g", [force(500), force(600)]), ("Spin at 500 x g, then 900 x g", [force(500), force(900)]),
        ("Spin at 13 000 rpm", []), ("Spin at 13000", []), ("Spin at 13000 for 5 min", []), ("Spin at 0 rpm", []),
    ] as [(String, [SpinSpeed])])
    func unclearSpeeds(text: String, options: [SpinSpeed]) {
        #expect(StepReader.speed(in: text) == .unclear(options))
    }

    @Test(arguments: ["Add 5 g of salt", "Spin at full speed", "Leave at 37 for 5 min", "Mix 3 x 5 mL"])
    func noSpeed(text: String) {
        #expect(StepReader.speed(in: text) == .none)
    }

    /// A spin's bare number is a speed, so it is asked about once.
    @Test func aBareNumberIsAskedAboutOnce() {
        #expect(StepReader.temperature(in: "Spin at 13000 for 5 min") == .none)
        #expect(StepReader.waits(in: "Spin at 13000 for 5 min") == [.read(StepWait(time: TimeSpan(5, .minutes)))])
    }

    // MARK: Several times

    private static func wait(_ minutes: Double, _ count: Int = 1) -> StepWait { StepWait(time: TimeSpan(minutes, .minutes), count: count) }

    @Test(arguments: [
        ("Spin 1 min, then incubate 5 min", [wait(1), wait(5)]), ("Mix 5 min, rest 5 min", [wait(5), wait(5)]),
        ("Mix 5 min. Rest 1 h 30 min and tap for 30 s", [wait(5), wait(90), wait(0.5)]), ("Mix | 5 min | 10 min", [wait(5), wait(10)]),
        ("Rest 5 min, then repeat step 3", [wait(5)]),
        ("Wash 3 x 5 min", [wait(5, 3)]), ("Wash 3x5 min", [wait(5, 3)]), ("Wash 5 min x 3", [wait(5, 3)]), ("Wash 5 min (3x)", [wait(5, 3)]),
        ("Wash 5 min, three times", [wait(5, 3)]), ("Wash 5 min twice", [wait(5, 2)]), ("3 washes of 5 min", [wait(5, 3)]),
        ("Wash 3 times, 5 min each", [wait(5, 3)]), ("Mix 1 min, then wash 3 x 5 min", [wait(1), wait(5, 3)]),
        ("Rest 5 min, 3 x 2 mL to the tube", [wait(5)]),
    ] as [(String, [StepWait])])
    func severalTimesAreSeveralTimers(text: String, expected: [StepWait]) {
        #expect(StepReader.waits(in: text) == expected.map { .read($0) })
    }

    @Test(arguments: [
        ("Spin 1 min, then wait 5 to 10 min", [.read(wait(1)), .unclear([wait(5), wait(10)])]),
        ("Spin 1 min, then leave overnight", [.read(wait(1)), .unclear([])]),
        ("Wash 3 x 5-10 min", [.unclear([wait(5, 3), wait(10, 3)])]), ("Wash 2-3 x 5 min", [.unclear([wait(5, 2), wait(5, 3)])]),
        ("Wash 3x for 5 min", [.unclear([wait(5, 3), wait(5)])]), ("Wash 3 times for 5 min", [.unclear([wait(5, 3), wait(5)])]),
        ("Mix 1 min, rest 5 min, 3 times", [.unclear([wait(1, 3), wait(1)]), .unclear([wait(5, 3), wait(5)])]),
        ("3 x (1 min on, 2 min off)", [.unclear([wait(1)]), .unclear([wait(2)])]),
        ("Mix 1 min, rest 5 min. Repeat.", [.unclear([wait(1)]), .unclear([wait(5)])]),
        ("Mix 5 min rest 10 min", [.unclear([wait(5)]), .unclear([wait(10)])]),
        ("Wash 3 x 5 min (15 min total)", [.read(wait(5, 3)), .unclear([wait(15)])]),
    ] as [(String, [Reading<StepWait>])])
    func eachUnclearTimeIsAskedAboutOnItsOwn(text: String, expected: [Reading<StepWait>]) {
        #expect(StepReader.waits(in: text) == expected)
    }
}
