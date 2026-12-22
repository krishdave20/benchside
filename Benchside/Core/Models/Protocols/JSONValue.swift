import Foundation

/// Any JSON. Reading a file into this first, and not straight into our own types, lets the
/// importer name the exact field that is wrong and notice fields it does not know.
enum JSONValue: Hashable, Codable, Sendable {
    case object([String: JSONValue])
    case array([JSONValue])
    case text(String)
    case number(Double)
    case bool(Bool)
    case null

    init(from decoder: any Decoder) throws {
        let container = try decoder.singleValueContainer()
        if container.decodeNil() {
            self = .null
        } else if let value = try? container.decode(String.self) {
            self = .text(value)
        } else if let value = try? container.decode(Bool.self) {
            self = .bool(value)
        } else if let value = try? container.decode(Double.self) {
            self = .number(value)
        } else if let value = try? container.decode([JSONValue].self) {
            self = .array(value)
        } else {
            self = .object(try container.decode([String: JSONValue].self))
        }
    }

    func encode(to encoder: any Encoder) throws {
        var container = encoder.singleValueContainer()
        switch self {
        case .object(let value): try container.encode(value)
        case .array(let value): try container.encode(value)
        case .text(let value): try container.encode(value)
        case .number(let value): try container.encode(value)
        case .bool(let value): try container.encode(value)
        case .null: try container.encodeNil()
        }
    }

    /// The first field name given twice in one object. Foundation keeps one of the two and
    /// says nothing. Expects text that has already been read as JSON.
    static func repeatedField(in data: Data) -> String? {
        let bytes = [UInt8](data)
        let quote = UInt8(ascii: "\""), backslash = UInt8(ascii: "\\")
        var open: [Set<String>] = []
        var index = 0
        while index < bytes.count {
            switch bytes[index] {
            case UInt8(ascii: "{"): open.append([])
            case UInt8(ascii: "}"): _ = open.popLast()
            case quote:
                let start = index
                index += 1
                while index < bytes.count, bytes[index] != quote { index += bytes[index] == backslash ? 2 : 1 }
                let end = min(index, bytes.count - 1)
                // A string is a field name if a colon comes next.
                let next = bytes[(end + 1)...].first { !" \t\r\n".utf8.contains($0) }
                guard next == UInt8(ascii: ":"), !open.isEmpty,
                    let name = try? JSONDecoder().decode(String.self, from: Data(bytes[start...end]))
                else { break }
                if !open[open.count - 1].insert(name).inserted { return name }
            default: break
            }
            index += 1
        }
        return nil
    }
}
