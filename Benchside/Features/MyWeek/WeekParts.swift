import SwiftUI

/// A heading on the page, between two sheets.
struct WeekTitle: View {
    let words: String
    init(_ words: String) { self.words = words }

    var body: some View {
        Text(words).font(Look.title(.title2)).accessibilityAddTraits(.isHeader).onPage()
    }
}

/// A row that opens a page, with a count if there is something to count.
struct WeekRow: View {
    let title: String
    let symbol: String
    var count = 0
    var detail: String?

    var body: some View {
        Label {
            VStack(alignment: .leading, spacing: 2) {
                Text(title).font(.system(.title3, design: .rounded, weight: .semibold))
                if let detail { Text(detail).font(.subheadline).foregroundStyle(Look.faintInk) }
            }
        } icon: {
            Image(systemName: symbol).foregroundStyle(Look.accent)
        }
        .badge(count)
        .frame(minHeight: 44)
    }
}

/// A round box to tick, with room for a finger.
struct TickButton: View {
    let isDone: Bool
    /// What it ticks off, for VoiceOver.
    let label: String
    let act: () -> Void

    var body: some View {
        Button(action: act) {
            Image(systemName: isDone ? "checkmark.circle.fill" : "circle")
                .font(.title2)
                .foregroundStyle(Look.accent)
                .frame(minWidth: 44, minHeight: 44)
                .contentShape(Rectangle())
        }
        // In a list, a plain button would also react to a tap anywhere in the row.
        .buttonStyle(.borderless)
        .accessibilityLabel(label)
        .accessibilityValue(Copy.text(isDone ? "week.tick.done" : "week.tick.open"))
        .accessibilityHint(Copy.text(isDone ? "week.tick.hint.open" : "week.tick.hint.done"))
    }
}

/// The three dots at the end of a row.
struct MoreMenu<Items: View>: View {
    let about: String
    @ViewBuilder let items: Items

    var body: some View {
        Menu { items } label: {
            Image(systemName: "ellipsis")
                .foregroundStyle(Look.faintInk)
                .frame(minWidth: 44, minHeight: 44)
                .contentShape(Rectangle())
        }
        .buttonStyle(.borderless)
        .accessibilityLabel(Copy.text("entry.more.about", about))
    }
}

/// A page with nothing on it yet.
struct WeekEmpty: View {
    let name: String
    let labware: Labware.Kind

    var body: some View {
        VStack(spacing: 14) {
            Labware(kind: labware, mood: .asleep).frame(height: 130).lands()
            Text(Copy.text("week.empty.\(name).title")).font(Look.title(.title2)).accessibilityAddTraits(.isHeader)
            Text(Copy.text("week.empty.\(name).body")).foregroundStyle(Look.faintInk)
        }
        .multilineTextAlignment(.center)
        .frame(maxWidth: .infinity)
        .padding(.vertical, 12)
        .onPage()
    }
}

/// Said on every page that shows what `MyWeek` keeps, because it changes what someone writes down on paper.
struct WeekNotice: View {
    @Environment(MyWeek.self) private var week

    var body: some View {
        if week.isNotSaved {
            Label(Copy.text("log.notSaved"), systemImage: "exclamationmark.triangle.fill")
                .symbolRenderingMode(.multicolor)
                .font(.callout)
                .onPage()
        }
    }
}
