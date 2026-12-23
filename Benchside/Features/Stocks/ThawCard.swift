import SwiftUI

/// Thaws of one saved bottle: a button to tap each time, and a limit if the person wants one. A
/// bottle that is not counted shows only the button.
struct ThawCard: View {
    let bottle: Stock
    @Environment(ItemKeeper<Stock>.self) private var shelf
    @State private var isOpen = false
    private let text = ThawText()

    var body: some View {
        // A box around one button would be a box in a box.
        if bottle.thawCount == 0, text.line(bottle) == nil, text.limit(bottle) == nil { add } else { card }
    }

    private var add: some View {
        Button { shelf.put(bottle.thawed(on: .today)) } label: {
            Label(Copy.text("thaw.count.add"), systemImage: "snowflake").frame(maxWidth: .infinity)
        }
        .buttonStyle(InkButtonStyle())
        .sensoryFeedback(.success, trigger: bottle.thawCount) { $1 > $0 }
    }

    private var card: some View {
        VStack(alignment: .leading, spacing: 12) {
            if let line = text.line(bottle) {
                Text(line).font(.headline).monospacedDigit().accessibilityLabel(text.line(bottle, spoken: true) ?? line)
            }
            if let limit = text.limit(bottle) {
                Label(limit, systemImage: bottle.isAtThawLimit ? "hand.raised.fill" : "hand.raised")
                    .font(.subheadline.weight(.semibold))
            }
            add
            if bottle.thawCount > 0 {
                Button { isOpen.toggle() } label: {
                    HStack {
                        Text(Copy.text("thaw.more"))
                        Spacer(minLength: 8)
                        Image(systemName: isOpen ? "chevron.up" : "chevron.down").font(.caption.bold())
                    }
                    .frame(minHeight: 44)
                    .contentShape(Rectangle())
                }
                .buttonStyle(.plain)
                .accessibilityValue(Copy.text(isOpen ? "thaw.more.open" : "thaw.more.closed"))
                if isOpen { details }
            }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .sketchCard()
    }

    private var details: some View {
        VStack(alignment: .leading, spacing: 4) {
            if let limit = bottle.ownThawLimit {
                HStack {
                    Stepper(value: Binding(get: { limit }, set: { setLimit($0) }), in: 1...99) {
                        Text(Copy.text("thaw.limit", String(limit))).monospacedDigit()
                    }
                    remove(label: Copy.text("thaw.limit.clear")) { setLimit(nil) }
                }
            } else {
                Button(Copy.text("thaw.limit.add")) { setLimit(max(bottle.thawCount, 1)) }
                    .frame(minHeight: 44)
                    .foregroundStyle(Look.accent)
            }
            ForEach(Array((bottle.thaws ?? []).reversed().enumerated()), id: \.offset) { _, day in
                HStack {
                    Text(StockText().day(day)).monospacedDigit()
                    Spacer(minLength: 8)
                    remove(label: Copy.text("thaw.count.remove", StockText().day(day, spoken: true))) {
                        shelf.put(bottle.withoutThaw(on: day))
                    }
                }
            }
        }
    }

    private func setLimit(_ limit: Int?) {
        var changed = bottle
        changed.thawLimit = limit
        shelf.put(changed)
    }

    private func remove(label: String, _ act: @escaping () -> Void) -> some View {
        Button(action: act) {
            Image(systemName: "xmark").font(.subheadline.bold()).frame(width: 44, height: 44).contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .accessibilityLabel(label)
    }
}
