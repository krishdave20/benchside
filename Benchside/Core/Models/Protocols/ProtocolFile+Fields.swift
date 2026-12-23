extension ProtocolFile {
    /// The fields of one object in the file, and where that object is.
    struct Fields {
        let values: [String: JSONValue]
        let place: [String]

        init(values: [String: JSONValue], place: [String]) {
            self.values = values
            self.place = place
        }

        init(_ json: JSONValue, at place: [String]) throws {
            guard case .object(let values) = json else {
                throw ReadError(place: place.joined(separator: ", "), problem: .wrongKind(expected: .object))
            }
            self.init(values: values, place: place)
        }

        func error(_ field: String, _ problem: Problem) -> ReadError {
            ReadError(place: (place + [field]).joined(separator: ", "), problem: problem)
        }

        /// A misspelled field would otherwise be dropped without a word.
        func allowOnly(_ known: Set<String>) throws {
            if let unknown = values.keys.filter({ !known.contains($0) }).min() { throw error(unknown, .unknownField) }
        }

        func has(_ field: String) -> Bool { values[field] != nil }

        private func required(_ field: String) throws -> JSONValue {
            guard let value = values[field] else { throw error(field, .missing) }
            return value
        }

        func text(_ field: String) throws -> String {
            guard case .text(let text) = try required(field) else {
                throw error(field, .wrongKind(expected: .text))
            }
            return text
        }

        func optionalText(_ field: String) throws -> String? { has(field) ? try text(field) : nil }

        /// Text that cannot be blank.
        func name(_ field: String) throws -> String {
            let text = try text(field)
            guard !text.isBlank else { throw error(field, .blank) }
            return text
        }

        func wholeNumber(_ field: String) throws -> Int {
            guard case .number(let number) = try required(field), let whole = Int(exactly: number) else {
                throw error(field, .wrongKind(expected: .wholeNumber))
            }
            return whole
        }

        /// A list of objects. `each` names one of them in errors, as in "step 2".
        func list(_ field: String, each: String) throws -> [Fields] {
            guard case .array(let items) = try required(field) else {
                throw error(field, .wrongKind(expected: .list))
            }
            return try items.enumerated().map { try Fields($1, at: place + ["\(each) \($0 + 1)"]) }
        }

        /// A list of text, with at least one entry and none of them blank.
        func names(_ field: String) throws -> [String] {
            guard case .array(let items) = try required(field) else {
                throw error(field, .wrongKind(expected: .list))
            }
            guard !items.isEmpty else { throw error(field, .blank) }
            return try items.map { item in
                guard case .text(let text) = item else { throw error(field, .wrongKind(expected: .text)) }
                guard !text.isBlank else { throw error(field, .blank) }
                return text
            }
        }

        // MARK: Quantities

        /// Nil if the field is not there.
        func quantity(_ field: String, as types: [any Quantity.Type]) throws -> (any Quantity)? {
            guard let text = try optionalText(field) else { return nil }
            do {
                return try FileQuantity.read(text, as: types)
            } catch {
                throw self.error(field, error)
            }
        }

        func positive(_ field: String, as types: [any Quantity.Type]) throws -> RecordedValue? {
            guard let quantity = try quantity(field, as: types) else { return nil }
            guard quantity.baseValue > 0 else { throw error(field, .notPositive) }
            return quantity.recorded
        }

        /// The timer rules check that the time is more than zero.
        func time(_ text: String, _ field: String) throws -> TimeSpan {
            do {
                return TimeSpan(baseValue: try FileQuantity.read(text, as: [TimeSpan.self]).baseValue)
            } catch {
                throw self.error(field, error)
            }
        }
    }
}
