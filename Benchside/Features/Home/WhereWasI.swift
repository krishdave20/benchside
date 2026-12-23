import Foundation
import SwiftUI

/// A plate or mix that was left half done, to go straight back to after the app was closed.
enum HalfDone: Equatable {
    case plate(PlateSheet)
    case mix(MixSheet, next: MixSheet.Plan.Row)

    /// Later than this it is not "where was I" any more. The plate is still in its own list.
    static let fresh: TimeInterval = 24 * 3600

    /// The one touched last. Nil if nothing was started, everything is in, or it was too long ago.
    static func latest(plates: [PlateSheet], mixes: [MixSheet], now: Date = .now, locale: Locale = .autoupdatingCurrent) -> HalfDone? {
        let half = plates.compactMap(halfFilled) + mixes.compactMap { halfMixed($0, locale) }
        return half.filter { $0.touched.map { now.timeIntervalSince($0) < fresh } ?? false }
            .max { ($0.touched ?? .distantPast) < ($1.touched ?? .distantPast) }
    }

    // Not named after the cases: `.plate(sheet)` would then mean this function, and never end.
    private static func halfFilled(_ sheet: PlateSheet) -> HalfDone? {
        sheet.stage == .filling && !sheet.map.filled.isEmpty && !sheet.map.isDone ? .plate(sheet) : nil
    }

    private static func halfMixed(_ sheet: MixSheet, _ locale: Locale) -> HalfDone? {
        guard sheet.isMixing, !sheet.added.isEmpty, case .done(let plan) = sheet.outcome(locale: locale),
            let next = sheet.next(in: plan) else { return nil }
        return .mix(sheet, next: next)
    }

    private var touched: Date? {
        switch self {
        case .plate(let sheet): sheet.touched
        case .mix(let sheet, _): sheet.touched
        }
    }

    var page: HomePage {
        switch self {
        case .plate(let sheet): .plate(sheet.id)
        case .mix: .masterMix
        }
    }

    /// "Plate 2: next is B4, Control, 10 µL"
    func words(spoken: Bool = false) -> String {
        switch self {
        case .plate(let sheet):
            let text = PlateText()
            let next = sheet.map.next.map { [$0.name, text.contents(of: $0, sheet.map, spoken: spoken)].compactMap(\.self).joined(separator: ", ") }
            return Copy.text("held.next", text.title(sheet.map), next ?? "")
        case .mix(_, let row):
            let text = QuantityText()
            let volume = spoken
                ? text.spoken(.volume(row.volume), field: .componentVolume, precision: .result)
                : text.screen(.volume(row.volume), field: .componentVolume, precision: .result)
            return Copy.text("held.next", Copy.text("mix.title"), "\(row.name), \(volume)")
        }
    }
}

/// One line on the Bench page while something is half done. With nothing half done it takes no room.
struct WhereWasI: View {
    @Environment(ItemKeeper<PlateSheet>.self) private var plates
    @Environment(ItemKeeper<MixSheet>.self) private var mixes

    var body: some View {
        if let half = HalfDone.latest(plates: plates.items, mixes: mixes.items) {
            NavigationLink(value: half.page) {
                HStack(spacing: 12) {
                    VStack(alignment: .leading, spacing: 2) {
                        Text(Copy.text("held.title")).font(.system(.body, design: .rounded, weight: .semibold))
                        Text(half.words()).font(.subheadline).foregroundStyle(Look.faintInk).lineLimit(3)
                    }
                    .multilineTextAlignment(.leading)
                    Spacer(minLength: 8)
                    Image(systemName: "chevron.forward").imageScale(.small).foregroundStyle(Look.faintInk)
                }
                .monospacedDigit()
                .frame(minHeight: 56)
                .contentShape(Rectangle())
            }
            .buttonStyle(.plain)
            .sketchCard()
            .accessibilityLabel("\(Copy.text("held.title")) \(half.words(spoken: true))")
        }
    }
}
