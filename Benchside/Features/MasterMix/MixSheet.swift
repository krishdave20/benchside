import Foundation

/// A master mix as somebody wrote it down, and which reagents are already in. It is saved as it is
/// typed, so a closed app loses neither. No views, so tests reach it.
struct MixSheet: Identifiable, Codable, Equatable, Sendable {
    struct Reagent: Identifiable, Codable, Equatable, Sendable {
        var id = UUID()
        var name = ""
        /// Typed, in µL for one reaction.
        var volume = ""
        /// Differs from tube to tube, as a template does, so it stays out of the mix.
        var isAddedPerTube = false

        var isBlank: Bool { name.isBlank && volume.isBlank }
    }

    /// What the number for the extra counts.
    enum Extra: String, Codable, Sendable, CaseIterable {
        case percent, reactions, microliters
    }

    /// What went into the tube, as it was at that moment. The recipe may change afterwards.
    struct Added: Codable, Equatable, Sendable {
        let name: String
        let volume: Volume
    }

    var id = UUID()
    /// Nil in mixes saved before they had names.
    var name: String?
    /// The plate it was made for.
    var plate: UUID?
    /// When it was last opened or changed, to put the latest one first. Nil in older mixes.
    var used: Date?
    var reagents: [Reagent] = []
    var reactions = ""
    var extra = ""
    var extraKind = Extra.percent
    /// True while the list to tick is up, and false while the amounts are being changed.
    var isMixing = false
    var kept = NotebookMark()
    private(set) var added: [UUID: Added] = [:]
    /// Every tap, so "back" also works after the app was closed. Nil in mixes saved before there was one.
    private(set) var taps: [Tap]?
    /// The last tap at the bench.
    private(set) var touched: Date?

    /// One tap, and what stood there before it.
    struct Tap: Codable, Equatable, Sendable {
        let row: UUID
        let name: String
        let before: Added?
    }

    var isBlank: Bool { (name ?? "").isBlank && plate == nil && !hasAmounts }
    private var hasAmounts: Bool { !(reagents.allSatisfy(\.isBlank) && reactions.isBlank && extra.isBlank && added.isEmpty) }

    // MARK: The amounts

    /// The list to work from.
    struct Plan: Equatable {
        struct Row: Identifiable, Equatable {
            let id: UUID
            let name: String
            let volume: Volume
            var item: RecordedItem { RecordedItem(.componentVolume, volume, name: name) }
        }

        let rows: [Row]
        let record: CalculationRecord
    }

    enum Outcome: Equatable {
        /// Still to fill in. Nothing is wrong yet.
        case incomplete
        /// The name of what does not read as a number.
        case unreadable(String)
        case refused(CalculationError)
        case done(Plan)
    }

    func outcome(locale: Locale = .autoupdatingCurrent) -> Outcome {
        let entered = reagents.filter { !$0.isBlank }
        guard !entered.isEmpty, entered.allSatisfy({ !$0.name.isBlank && !$0.volume.isBlank }), !reactions.isBlank, !extra.isBlank
        else { return .incomplete }
        var parts: [MixComponent] = []
        for reagent in entered {
            guard let volume = NumberEntry.read(reagent.volume, locale: locale) else { return .unreadable(reagent.name.trimmed) }
            parts.append(MixComponent(
                name: reagent.name.trimmed, volumePerReaction: Volume(volume, .microliters), isAddedPerTube: reagent.isAddedPerTube))
        }
        let names = CalculationText()
        guard let count = NumberEntry.count(reactions, locale: locale) else { return .unreadable(names.name(.reactions)) }
        guard let more = NumberEntry.read(extra, locale: locale) else { return .unreadable(names.name(.overage)) }
        let overage: MasterMix.Overage =
            switch extraKind {
            case .percent: .percent(more)
            case .reactions: .extraReactions(more)
            case .microliters: .deadVolume(Volume(more, .microliters))
            }
        do {
            let made = try MasterMix.plan(components: parts, reactions: count, overage: overage)
            // The totals come back in the order the shared reagents went in.
            let rows = zip(entered.filter { !$0.isAddedPerTube }, made.output.totals).map {
                Plan.Row(id: $0.id, name: $1.name, volume: $1.volume)
            }
            return .done(Plan(rows: rows, record: made.record))
        } catch let error as CalculationError {
            return .refused(error)
        } catch {
            return .incomplete
        }
    }

    // MARK: Ticking off

    enum State: Equatable {
        case waiting, isIn
        /// It went in, and the amount was changed after that. It must not look finished.
        case changed(from: Volume)
    }

    func state(of row: Plan.Row) -> State {
        guard let before = added[row.id]?.volume else { return .waiting }
        return abs(before / row.volume - 1) < 1e-9 ? .isIn : .changed(from: before)
    }

    /// Ticks a reagent, or takes the tick away. One whose amount has changed is ticked at the new one.
    mutating func toggle(_ row: Plan.Row, at date: Date = .now) {
        taps = (taps ?? []) + [Tap(row: row.id, name: row.name, before: added[row.id])]
        touched = date
        added[row.id] = state(of: row) == .isIn ? nil : Added(name: row.name, volume: row.volume)
    }

    /// The first one still to go in. One whose amount changed after it went in is left to the person.
    func next(in plan: Plan) -> Plan.Row? { plan.rows.first { state(of: $0) == .waiting } }

    /// Takes back the last tap, and says which reagent it was.
    mutating func back(at date: Date = .now) -> String? {
        guard let tap = taps?.popLast() else { return nil }
        added[tap.row] = tap.before
        touched = date
        return tap.name
    }

    func isAllIn(_ plan: Plan) -> Bool { plan.rows.allSatisfy { state(of: $0) == .isIn } }

    /// In the tube, but no longer on the list, because it was taken off after it went in.
    func strays(_ plan: Plan) -> [Added] {
        let listed = Set(plan.rows.map(\.id))
        return added.filter { !listed.contains($0.key) }.map(\.value).sorted { $0.name < $1.name }
    }

    /// The same mix once more, in a fresh tube. It is a new entry in the Notebook too.
    mutating func startAgain() {
        added = [:]
        taps = nil
        touched = nil
        kept = NotebookMark()
    }
}
