import SwiftUI

/// A date that may be missing. Without one it shows a button to add it, and never a guess.
struct DayField: View {
    @Binding var day: CalendarDay?
    /// The words for the field. `.add` and `.clear` after it are the two buttons.
    let key: String
    /// The last day that can be picked, or nil for any day.
    var last: CalendarDay?
    var isOnTape = true

    var body: some View {
        if let day {
            HStack {
                picker(day)
                    .labelsHidden()
                    .tint(isOnTape ? Tape.pen : Look.accent)
                Spacer(minLength: 0)
                Button { self.day = nil } label: {
                    Image(systemName: "xmark").font(.subheadline.bold()).frame(width: 44, height: 44).contentShape(Rectangle())
                }
                .buttonStyle(.plain)
                .accessibilityLabel(Copy.text(key + ".clear"))
            }
        } else {
            Button { day = .today } label: {
                Label(Copy.text(key + ".add"), systemImage: "calendar")
                    .font(isOnTape ? Tape.marker(20) : .body)
                    .frame(maxWidth: .infinity, minHeight: 44, alignment: .leading)
                    .contentShape(Rectangle())
            }
            .buttonStyle(.plain)
            .foregroundStyle(isOnTape ? Tape.pen : Look.accent)
        }
    }

    @ViewBuilder private func picker(_ day: CalendarDay) -> some View {
        let chosen = Binding(get: { day.date() }, set: { self.day = CalendarDay($0) })
        // Up to the end of the last day, because the picker works with moments.
        let end = last.map { $0.date().addingTimeInterval(11 * 3600) } ?? .distantFuture
        let picker = DatePicker(Copy.text(key), selection: chosen, in: ...end, displayedComponents: .date)
        // The tape is pale in dark mode too.
        if isOnTape { picker.environment(\.colorScheme, .light) } else { picker }
    }
}

/// The expiry date in a list, only when it is near or has passed.
struct NearExpiry: View {
    let day: CalendarDay?

    var body: some View {
        if let words = StockText().nearExpiry(day) {
            Label(words, systemImage: "calendar")
                .labelStyle(.tight)
                .font(.subheadline.weight(.semibold))
                .monospacedDigit()
        }
    }
}
