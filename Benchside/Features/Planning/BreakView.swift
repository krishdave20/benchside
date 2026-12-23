import SwiftUI

/// "Getting coffee": how long there is until something needs the person.
struct BreakView: View {
    let board: TimerBoard
    @Environment(DayBook.self) private var book
    @Environment(\.dismiss) private var dismiss
    private let text = PlanText()

    var body: some View {
        NavigationStack {
            ScrollView {
                // The board keeps dates, so this only has to be drawn again.
                TimelineView(.periodic(from: .now, by: 1)) { moment in
                    content(book.benchBreak(board.timers, at: moment.date), at: moment.date)
                }
                .padding(20)
            }
            .background { PageBackground() }
            .foregroundStyle(Look.ink)
            .navigationTitle(Copy.text("break.title"))
            .navigationBarTitleDisplayMode(.inline)
            .toolbar { ToolbarItem(placement: .confirmationAction) { Button(Copy.text("protocol.done")) { dismiss() } } }
        }
        .tint(Look.accent)
    }

    private func content(_ look: BenchBreak, at date: Date) -> some View {
        VStack(alignment: .leading, spacing: 22) {
            if !look.now.isEmpty {
                section("break.now", look.now)
            } else if let next = look.next {
                headline(next, at: date)
            } else {
                Text(Copy.text("break.none")).font(Look.title(.title2))
            }
            let later = look.now.isEmpty ? Array(look.coming.dropFirst()) : look.coming
            if !later.isEmpty {
                VStack(alignment: .leading, spacing: 14) {
                    heading("break.then")
                    ForEach(later, id: \.reason) { need in
                        VStack(alignment: .leading, spacing: 2) {
                            Text(when(need, on: date)).font(Look.number(.headline)).monospacedDigit().foregroundStyle(Look.accent)
                            Text(text.reason(need.reason))
                        }
                        .accessibilityElement(children: .combine)
                    }
                }
                .sketchCard()
            }
            if !look.uncounted.isEmpty { section("break.uncounted", look.uncounted) }
            Text(Copy.text("break.scope")).font(.callout).foregroundStyle(Look.faintInk)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
    }

    private func headline(_ next: BenchBreak.Need, at date: Date) -> some View {
        let left = TimeSpan(max(0, next.date.timeIntervalSince(date)), .seconds)
        return VStack(alignment: .leading, spacing: 8) {
            Text(TimerClock.text(left))
                .font(Look.number(.largeTitle)).monospacedDigit()
                .accessibilityLabel(Copy.text("timers.left", TimerClock.spoken(left)))
            Text(when(next, on: date)).font(Look.title(.title3)).monospacedDigit()
            Text(text.reason(next.reason)).font(.title3)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .sketchCard()
        .accessibilityElement(children: .combine)
    }

    private func when(_ need: BenchBreak.Need, on date: Date) -> String {
        Copy.text(need.isEstimate ? "break.until.estimate" : "break.until", text.time(need.date, on: date))
    }

    private func heading(_ key: String) -> some View {
        Text(Copy.text(key)).font(Look.title(.title3)).accessibilityAddTraits(.isHeader)
    }

    private func section(_ key: String, _ reasons: [BenchBreak.Reason]) -> some View {
        VStack(alignment: .leading, spacing: 10) {
            heading(key)
            ForEach(reasons, id: \.self) { Text(text.reason($0)) }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .sketchCard()
    }
}

/// The way in, on the Timers tab. It shows only while there is something to count.
struct BreakButton: View {
    let board: TimerBoard
    @State private var isOpen = false
    @Environment(DayBook.self) private var book

    var body: some View {
        Group {
            if !book.benchBreak(board.timers, at: .now).isEmpty {
                Button { isOpen = true } label: {
                    Label(Copy.text("break.button"), systemImage: "cup.and.saucer").frame(maxWidth: .infinity)
                }
                .buttonStyle(InkButtonStyle())
            }
        }
        .sheet(isPresented: $isOpen) { BreakView(board: board) }
    }
}
