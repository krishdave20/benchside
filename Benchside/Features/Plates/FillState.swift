import Foundation

/// A plate being filled or a master mix being ticked off, seen the same way: a title, what is next,
/// and one tap forward or back. The taps are the ones the buttons make.
@MainActor struct FillState {
    enum Target: Hashable {
        case plate(UUID), mix(UUID)
        var id: UUID { switch self { case .plate(let id), .mix(let id): id } }
    }

    /// The well or reagent to do next, worded with all that is said about it.
    struct Line: Equatable {
        /// The well, or the ID of the reagent. Two reagents can have the same name and volume.
        let place: String
        let name: String
        let screen: String
        let spoken: String
    }

    let plates: ItemKeeper<PlateSheet>
    let mixes: ItemKeeper<MixSheet>
    var locale = Locale.autoupdatingCurrent

    /// On the screen where things are marked. Not while a plate is painted or amounts are typed.
    func isOpen(_ target: Target) -> Bool {
        switch target {
        case .plate(let id): plates[id]?.stage == .filling
        case .mix(let id): mix(id) != nil
        }
    }

    func isNotSaved(_ target: Target) -> Bool {
        switch target {
        case .plate: plates.notice == .notSaved
        case .mix: mixes.notice == .notSaved
        }
    }

    func title(_ target: Target) -> String {
        switch target {
        case .plate(let id): plates[id].map { PlateText().title($0.map) } ?? ""
        case .mix(let id): mixes[id]?.title ?? Copy.text("mix.title")
        }
    }

    /// Nil if nothing is left to mark.
    func next(_ target: Target) -> Line? {
        switch target {
        case .plate(let id):
            guard let map = plates[id]?.map, let well = map.next else { return nil }
            func words(_ spoken: Bool) -> String {
                [well.name, PlateText().contents(of: well, map, spoken: spoken)].compactMap(\.self).joined(separator: ", ")
            }
            return Line(place: well.name, name: well.name, screen: words(false), spoken: words(true))
        case .mix(let id):
            guard let (sheet, plan) = mix(id), let row = sheet.next(in: plan) else { return nil }
            let text = QuantityText(), volume = RecordedValue.volume(row.volume)
            return Line(
                place: row.id.uuidString, name: row.name,
                screen: "\(row.name), \(text.screen(volume, field: .componentVolume, precision: .result))",
                spoken: "\(row.name), \(text.spoken(volume, field: .componentVolume, precision: .result))")
        }
    }

    /// Once nothing is next. A reagent whose amount changed after it went in is left to the person.
    func ending(_ target: Target) -> String {
        switch target {
        case .plate: Copy.text("fill.plate.done")
        case .mix(let id): Copy.text(mix(id).map { $0.sheet.isAllIn($0.plan) } == true ? "fill.mix.done" : "fill.mix.look")
        }
    }

    func mark(_ target: Target, at date: Date) -> Bool {
        switch target {
        case .plate(let id):
            guard var sheet = plates[id], let well = sheet.map.next, sheet.tap(well, at: date) else { return false }
            plates.put(sheet)
        case .mix(let id):
            guard var (sheet, plan) = mix(id), let row = sheet.next(in: plan) else { return false }
            sheet.toggle(row, at: date)
            mixes.put(sheet)
        }
        return true
    }

    /// Whether the last tap marked this one, so that taking it back takes back the right one.
    func isLast(_ line: Line, in target: Target) -> Bool {
        switch target {
        case .plate(let id): plates[id]?.map.marks.last.map { $0.isIn && $0.well.name == line.place } ?? false
        case .mix(let id): mixes[id]?.taps?.last.map { $0.row.uuidString == line.place && $0.before == nil } ?? false
        }
    }

    /// Takes back the last tap, and says so. Nil if there was none.
    func back(_ target: Target, at date: Date) -> String? {
        switch target {
        case .plate(let id):
            guard var sheet = plates[id], let well = sheet.back(at: date) else { return nil }
            plates.put(sheet)
            return Copy.text(sheet.map.filled.contains(well) ? "plate.said.in" : "plate.said.out", well.name)
        case .mix(let id):
            guard var sheet = mixes[id], let name = sheet.back(at: date) else { return nil }
            mixes.put(sheet)
            return Copy.text("mix.said.back", name)
        }
    }

    /// The one that was left half done, and when it was last touched.
    func halfDone(at now: Date) -> (target: Target, touched: Date)? {
        switch HalfDone.latest(plates: plates.items, mixes: mixes.items, now: now, locale: locale) {
        case .plate(let sheet): (.plate(sheet.id), sheet.touched ?? .distantPast)
        case .mix(let sheet, _): (.mix(sheet.id), sheet.touched ?? .distantPast)
        case nil: nil
        }
    }

    private func mix(_ id: UUID) -> (sheet: MixSheet, plan: MixSheet.Plan)? {
        guard let sheet = mixes[id], sheet.isMixing, case .done(let plan) = sheet.outcome(locale: locale) else { return nil }
        return (sheet, plan)
    }
}
