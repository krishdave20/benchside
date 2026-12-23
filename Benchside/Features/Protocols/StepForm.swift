import Foundation

/// A step while it is being typed. Numbers stay as text until the step is done, so half a
/// number is not an error yet.
struct StepForm: Identifiable, Hashable {
    enum Problem: Error, Hashable { case noName, time, temperature, speed }
    enum SpeedUnit: String, CaseIterable { case force = "× g", rpm }

    let id: UUID
    var name = ""
    var notes = ""
    var why = ""
    var time = ""
    var timeUnit = TimeSpan.Unit.minutes
    var temperature = ""
    var speed = ""
    var speedUnit = SpeedUnit.force
    /// A timer with several parts. It is kept as it is, since this form has room for one time.
    var program: TimerProgram?
    /// Nil until the person changes what to get ready.
    var ready: [Preparation]?

    init() { id = UUID() }

    init(_ step: ProtocolStep, locale: Locale = .autoupdatingCurrent) {
        id = step.id
        name = step.name
        notes = step.notes
        ready = step.ready
        why = step.why ?? ""
        if let single = step.timer?.singleTime {
            // The unit that gives the shortest number: 90 min and not 5400 s.
            let parts = FileQuantity.write(single).split(separator: " ")
            timeUnit = parts.last.flatMap { TimeSpan.Unit(rawValue: String($0)) } ?? .seconds
            time = NumberEntry.text(single.value(in: timeUnit), locale: locale)
        } else {
            program = step.timer
        }
        if let celsius = step.temperature { temperature = NumberEntry.text(celsius.value(in: .celsius), locale: locale) }
        switch step.speed {
        case .rpm(let value): (speed, speedUnit) = (NumberEntry.text(value.value(in: .rpm), locale: locale), .rpm)
        case .force(let value): (speed, speedUnit) = (NumberEntry.text(value.value(in: .timesGravity), locale: locale), .force)
        case nil: break
        }
    }

    // MARK: Several timers

    /// The step's timers, if it has more than one. Nil for one time, which has its own field.
    var waits: [StepWait]? { program?.waits }

    /// One time goes back into the field, and more become a program.
    mutating func set(_ waits: [StepWait], locale: Locale = .autoupdatingCurrent) {
        let new = StepForm(ProtocolStep(id: id, name: name, timer: .waits(waits)), locale: locale)
        (program, time, timeUnit) = (new.program, new.time, new.timeUnit)
    }

    /// Goes after the time in the field, if there is one that can be read.
    mutating func add(_ wait: StepWait, locale: Locale = .autoupdatingCurrent) {
        let typed = NumberEntry.read(time, locale: locale).flatMap { $0 > 0 ? [StepWait(time: TimeSpan($0, timeUnit))] : nil }
        set((waits ?? typed ?? []) + [wait], locale: locale)
    }

    /// The person's list, or what is found in the step as it is typed so far. A number that is still
    /// half typed counts as none.
    func toGetReady(locale: Locale = .autoupdatingCurrent) -> [Preparation] {
        (try? step(locale: locale))?.toGetReady ?? ProtocolStep(name: name, notes: notes, ready: ready).toGetReady
    }

    func step(locale: Locale = .autoupdatingCurrent) throws(Problem) -> ProtocolStep {
        guard !name.isBlank else { throw .noName }
        var step = ProtocolStep(id: id, name: name.trimmed, notes: notes.trimmed, timer: program, ready: ready, why: why)
        if program == nil, !time.isBlank {
            guard let number = NumberEntry.read(time, locale: locale), number > 0 else { throw .time }
            step.timer = .single(TimeSpan(number, timeUnit))
        }
        if !temperature.isBlank {
            guard let number = Self.signed(temperature, locale) else { throw .temperature }
            step.temperature = Temperature(number, .celsius)
        }
        if !speed.isBlank {
            guard let number = NumberEntry.read(speed, locale: locale) else { throw .speed }
            step.speed = speedUnit == .rpm
                ? .rpm(RotationalSpeed(number, .rpm)) : .force(CentrifugalForce(number, .timesGravity))
        }
        switch step.problem {
        case nil: return step
        case .noName: throw .noName
        case .badTimer: throw .time
        case .badTemperature: throw .temperature
        case .badSpeed: throw .speed
        }
    }

    /// Only temperatures go below zero.
    private static func signed(_ text: String, _ locale: Locale) -> Double? {
        let text = text.trimmed
        guard let first = text.first, "-−–".contains(first) else { return NumberEntry.read(text, locale: locale) }
        return NumberEntry.read(String(text.dropFirst()), locale: locale).map { -$0 }
    }
}
