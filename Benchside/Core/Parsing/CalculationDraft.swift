import Lexicon

/// A request being built. It tracks which parts of the sentence are used, because a number
/// that nothing used is the best sign of a misunderstanding.
struct CalculationDraft {
    let elements: [Element]
    var request: CalculationRequest
    var issues: [ParseIssue] = []
    var used: Set<Int> = []

    init(_ kind: CalculationKind, _ elements: [Element]) {
        self.elements = elements
        request = CalculationRequest(kind: kind)
    }

    mutating func set(_ field: Field, _ value: RecordedValue, from index: Int) {
        used.insert(index)
        note(index)
        request.known.append(RecordedItem(field, value, name: nil))
    }

    mutating func setPercent(_ field: Field, _ value: Double, from index: Int) {
        used.insert(index)
        note(index)
        request.untypedPercents.append(UntypedPercent(field: field, value: value))
    }

    /// Reports a doubtful number or unit in an element that is being used.
    private mutating func note(_ index: Int) {
        let element = elements[index]
        if let value = element.colloquial { issues.append(.assumedNumber(value)) }
        if let measurement = element.measurement, let meant = measurement.meant {
            issues.append(.possibleMishearing(heard: measurement.unit, meant: meant))
        }
    }

    // MARK: Looking around

    /// The word before an element, skipping articles.
    func word(before index: Int) -> String {
        var position = index - 1
        while position >= 0, ["a", "an", "the", "my"].contains(elements[position].text) { position -= 1 }
        return position >= 0 && elements[position].isWord ? elements[position].text : ""
    }

    func word(after index: Int) -> String {
        index + 1 < elements.count && elements[index + 1].isWord ? elements[index + 1].text : ""
    }

    func says(_ words: String...) -> Bool {
        elements.contains { words.contains($0.text) }
    }

    /// Unused elements that can hold the wanted type, with the value they would have.
    func candidates<T>(_ read: (RecordedValue) -> T?) -> [(index: Int, value: T, isSettled: Bool)] {
        elements.indices.filter { !used.contains($0) }.compactMap { index in
            guard let measurement = elements[index].measurement,
                let value = measurement.candidates.lazy.compactMap(read).first
            else { return nil }
            return (index, value, measurement.candidates.count == 1)
        }
    }

    // MARK: Volumes

    /// Volumes in order. "Mikes" counts as a volume only where a volume belongs, after "for" or "in".
    func volumes() -> [(index: Int, value: Volume, isSettled: Bool)] {
        candidates { if case .volume(let volume) = $0 { volume } else { nil } }.filter {
            $0.isSettled || ["for", "in", "into", "to", "make", "of"].contains(word(before: $0.index))
        }
    }

    mutating func setVolume(_ field: Field, _ volume: (index: Int, value: Volume, isSettled: Bool)) {
        set(field, .volume(volume.value), from: volume.index)
        if !volume.isSettled { assumeUnit(volume.index, .volume(volume.value)) }
    }

    mutating func assumeUnit(_ index: Int, _ value: RecordedValue) {
        guard let measurement = elements[index].measurement, measurement.candidates.count > 1 else { return }
        issues.append(.assumedUnit(spoken: measurement.unit, value))
    }

    // MARK: Finishing

    /// Reports everything that was not used.
    mutating func finish(_ lexicon: LabLexicon) -> Utterance.Result {
        for index in elements.indices where !used.contains(index) && !elements[index].isWord {
            if let measurement = elements[index].measurement, measurement.candidates.count > 1 {
                issues.append(.ambiguousUnit(spoken: measurement.unit, candidates: measurement.candidates))
            } else {
                issues.append(.unusedNumber(elements[index].text))
            }
        }
        let formWords = (request.form ?? "").lowercased().split(separator: " ").map(String.init)
        let unknown = elements.indices.filter { index in
            elements[index].isWord && !used.contains(index) && !Self.ordinaryWords.contains(elements[index].text)
                && !isTerm(at: index, lexicon) && !formWords.contains(elements[index].text)
        }.map { elements[$0].text }
        if !unknown.isEmpty { issues.append(.unknownWords(unknown)) }
        return (.calculate(request), issues)
    }

    private func isTerm(at index: Int, _ lexicon: LabLexicon) -> Bool {
        for length in 1...3 {
            for start in max(0, index - length + 1)...index where start + length <= elements.count {
                let phrase = elements[start..<start + length].map(\.text).joined(separator: " ")
                if !lexicon.terms(matching: phrase).isEmpty { return true }
            }
        }
        return false
    }

    /// Words that do not change what a calculation means. Any other word is reported.
    private static let ordinaryWords = Set(
        """
        a about add again against an and are at be by calculate calculation can concentration convert culture
        dilute diluted diluting dilution do dried dry figure final find flask for from get give gives go going
        gram grams have how i in into is it liquid liters make making many mass me microliters mix mixture
        molarity much my need needed of on out over per plate powder prepare put radius rate reach resuspend rotor
        rotors should so solid solution solutions some starting stock stocks strength take tell that the them then
        there to total tube tubes up us use using volume want water we weigh weight what what's whats when will
        with work working would you your i'm it's volumes buffer media medium percent gel bottle new vessel dish
        cells cell doubling double time growth between number work please now get got after serial each well wells
        steps step split splitting ratio plated colony colonies counted count reactions samples sample equals g
        speed force times rpm rcf gravity od primer primers off x microgram micrograms milligrams ml mils
        how's would could like be if had have number undiluted resuspended dissolve dissolved
        """.split(whereSeparator: \.isWhitespace).map(String.init))
}
