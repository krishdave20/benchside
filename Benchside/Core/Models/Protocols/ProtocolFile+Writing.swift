import Foundation

extension ProtocolFile {
    static let ending = "erlenprotocol"

    /// The protocol's name, without what a file name cannot have.
    static func fileName(for name: String) -> String {
        let safe = String(name.map { "/:\\".contains($0) || $0.isNewline ? "-" : $0 }.prefix(80)).trimmed
        // A name that begins with a dot is a hidden file.
        let shown = safe.drop { $0 == "." }
        return "\(shown.isEmpty ? "Protocol" : String(shown)).\(ending)"
    }

    /// Leaves out the ID and the version, which belong to this device's library.
    static func write(_ saved: BenchProtocol) throws -> Data {
        let content = saved.content
        var file: [String: JSONValue] = [
            "format": .text(format), "formatVersion": .number(Double(version(for: content))),
            "name": .text(content.name), "steps": .array(content.steps.map(json)),
        ]
        file["notes"] = json(content.notes)
        if !content.materials.isEmpty { file["materials"] = .array(content.materials.map(json)) }
        let encoder = JSONEncoder()
        encoder.outputFormatting = [.prettyPrinted, .sortedKeys, .withoutEscapingSlashes]
        return try encoder.encode(JSONValue.object(file))
    }

    /// The oldest version that has everything in the protocol, so an older app can still open most files.
    private static func version(for content: ProtocolContent) -> Int { content.steps.contains { $0.why != nil } ? 2 : 1 }

    /// Nil leaves the field out.
    private static func json(_ text: String?) -> JSONValue? {
        guard let text, !text.isBlank else { return nil }
        return .text(text)
    }

    private static func json(_ value: RecordedValue?) -> JSONValue? {
        value?.quantity.map { .text(FileQuantity.write($0)) }
    }

    private static func json(_ material: Material) -> JSONValue {
        var fields: [String: JSONValue] = ["name": .text(material.name)]
        fields["amount"] = json(material.amount)
        fields["concentration"] = json(material.concentration)
        fields["notes"] = json(material.notes)
        return .object(fields)
    }

    private static func json(_ step: ProtocolStep) -> JSONValue {
        var fields: [String: JSONValue] = ["name": .text(step.name)]
        fields["notes"] = json(step.notes)
        fields["why"] = json(step.why)
        fields["timer"] = step.timer.map(json)
        fields["temperature"] = step.temperature.map { .text(FileQuantity.write($0)) }
        fields["speed"] = step.speed.map { .text(write($0.quantity)) }
        return .object(fields)
    }

    /// Opens the `any` box, so the quantity's own units can be used.
    private static func write(_ quantity: some Quantity) -> String { FileQuantity.write(quantity) }

    private static func json(_ timer: TimerProgram) -> JSONValue {
        if let time = timer.singleTime { return .text(FileQuantity.write(time)) }
        let stages = timer.stages.map { stage in
            JSONValue.object([
                "repeats": .number(Double(stage.repeats)), "steps": .array(stage.steps.map(json)),
            ])
        }
        return .object(["stages": .array(stages)])
    }

    private static func json(_ step: TimerProgram.Step) -> JSONValue {
        var fields: [String: JSONValue] = [
            "time": .text(step.duration.map { FileQuantity.write($0) } ?? "hold")
        ]
        fields["name"] = json(step.name)
        fields["temperature"] = step.temperature.map { .text(FileQuantity.write($0)) }
        return .object(fields)
    }
}
