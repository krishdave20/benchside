import Foundation

/// Protocols as files, for import and export. docs/PROTOCOL_FILES.md describes the format.
enum ProtocolFile {
    static let format = "erlen-protocol"
    /// The newest one this app reads. Version 2 added the "why" of a step.
    static let formatVersion = 2

    /// Why a file was refused, and where. `place` counts from 1, as in "step 2, timer". It is
    /// empty if the problem is the whole file.
    struct ReadError: Error, Hashable {
        var place = ""
        var problem: Problem
    }

    enum Problem: Error, Hashable {
        enum Kind: Hashable { case object, list, text, wholeNumber, textOrObject }

        case notJSON
        case notAProtocolFile
        /// Written by a later version of the app.
        case newerFormat(Int)
        case missing, blank, unknownField
        /// Not one of the values this field can have.
        case unknownChoice(String)
        case givenTwice(field: String)
        case wrongKind(expected: Kind)
        /// Quantities are a number, a space and a unit.
        case noUnit(String)
        case badNumber(String)
        /// Not a unit we have, or one that could mean more than one thing.
        case unclearUnit(String)
        /// A real unit, but for something else, such as mL for a time.
        case wrongUnit(String)
        case notPositive
        /// Below absolute zero.
        case tooCold
        case badTimer(TimerRun.Problem)
    }

    /// Reads one protocol. It gets a new ID and starts at version 1. Throws `ReadError`.
    static func read(_ data: Data) throws -> BenchProtocol {
        try BenchProtocol(content(open(data)))
    }

    /// The fields of the whole file, once it is known to be a protocol this version can read.
    /// `extra` names fields that are allowed on top of the usual ones.
    static func open(_ data: Data, extra: Set<String> = []) throws -> Fields {
        guard let json = try? JSONDecoder().decode(JSONValue.self, from: data) else {
            throw ReadError(problem: .notJSON)
        }
        if let field = JSONValue.repeatedField(in: data) {
            throw ReadError(problem: .givenTwice(field: field))
        }
        let file = try Fields(json, at: [])
        guard try file.text("format") == format else { throw file.error("format", .notAProtocolFile) }
        let version = try file.wholeNumber("formatVersion")
        // Before anything else, since a later format may have fields this one does not.
        guard version <= formatVersion else { throw file.error("formatVersion", .newerFormat(version)) }
        guard version > 0 else { throw file.error("formatVersion", .badNumber("\(version)")) }
        try file.allowOnly(extra.union(["format", "formatVersion", "name", "notes", "materials", "steps"]))
        return file
    }

    static func content(_ file: Fields) throws -> ProtocolContent {
        try ProtocolContent(
            name: file.name("name"), notes: file.optionalText("notes") ?? "",
            materials: file.has("materials") ? file.list("materials", each: "material").map(material) : [],
            steps: file.list("steps", each: "step").map(step))
    }

    private static func material(_ fields: Fields) throws -> Material {
        try fields.allowOnly(["name", "amount", "concentration", "notes"])
        return try Material(
            name: fields.name("name"),
            amount: fields.positive("amount", as: FileQuantity.amounts),
            concentration: fields.positive("concentration", as: FileQuantity.concentrations),
            notes: fields.optionalText("notes") ?? "")
    }

    private static func step(_ fields: Fields) throws -> ProtocolStep {
        try fields.allowOnly(["name", "notes", "timer", "temperature", "speed", "why"])
        let step = try ProtocolStep(
            name: fields.name("name"), notes: fields.optionalText("notes") ?? "",
            timer: fields.has("timer") ? timer(in: fields) : nil,
            temperature: fields.quantity("temperature", as: [Temperature.self]) as? Temperature,
            speed: speed(in: fields), why: fields.optionalText("why"))
        switch step.problem {
        case .badTimer(let reason): throw fields.error("timer", .badTimer(reason))
        case .badTemperature: throw fields.error("temperature", .tooCold)
        case .badSpeed: throw fields.error("speed", .notPositive)
        case .noName, nil: return step
        }
    }

    private static func speed(in step: Fields) throws -> SpinSpeed? {
        switch try step.quantity("speed", as: [RotationalSpeed.self, CentrifugalForce.self]) {
        case let speed as RotationalSpeed: .rpm(speed)
        case let force as CentrifugalForce: .force(force)
        default: nil
        }
    }

    private static func timer(in step: Fields) throws -> TimerProgram {
        switch step.values["timer"] {
        case .text(let text): return .single(try step.time(text, "timer"))
        case .object(let values):
            let timer = Fields(values: values, place: step.place + ["timer"])
            try timer.allowOnly(["stages"])
            return try TimerProgram(stages: timer.list("stages", each: "stage").map(stage))
        default: throw step.error("timer", .wrongKind(expected: .textOrObject))
        }
    }

    private static func stage(_ fields: Fields) throws -> TimerProgram.Stage {
        try fields.allowOnly(["repeats", "steps"])
        let repeats = try fields.wholeNumber("repeats")
        let steps = try fields.list("steps", each: "step").map { part in
            try part.allowOnly(["name", "temperature", "time"])
            // A step with no time holds until someone ends it. The file has to say so, since a
            // time left out by accident would look the same.
            let time = try part.text("time")
            return try TimerProgram.Step(
                name: part.has("name") ? part.name("name") : nil,
                temperature: part.quantity("temperature", as: [Temperature.self]) as? Temperature,
                duration: time == "hold" ? nil : part.time(time, "time"))
        }
        return TimerProgram.Stage(steps: steps, repeats: repeats)
    }
}
