import ActivityKit
import SwiftUI
import WidgetKit

@main struct ErlenWidgets: WidgetBundle {
    var body: some Widget { TimerLiveActivity() }
}

/// The running timers on the Lock Screen and in the Dynamic Island. It draws what the app sent, and
/// decides nothing.
struct TimerLiveActivity: Widget {
    var body: some WidgetConfiguration {
        ActivityConfiguration(for: TimerActivityAttributes.self) { context in
            LockScreenTimers(state: context.state)
                .activityBackgroundTint(Ink.page)
                .activitySystemActionForegroundColor(Ink.ink)
        } dynamicIsland: { context in
            let state = context.state
            let first = state.first
            return DynamicIsland {
                DynamicIslandExpandedRegion(.leading) {
                    FlaskMark().frame(width: 30, height: 34).padding(.leading, 6)
                }
                DynamicIslandExpandedRegion(.center) {
                    if let first { Text(first.name).font(.system(.headline, design: .serif, weight: .bold)).lineLimit(1) }
                }
                DynamicIslandExpandedRegion(.trailing) {
                    if let first { Countdown(row: first).font(.system(.title2, design: .rounded, weight: .bold)).frame(maxWidth: 92) }
                }
                DynamicIslandExpandedRegion(.bottom) {
                    if let first { TimerLines(row: first, state: state, steps: 2).frame(maxWidth: .infinity, alignment: .leading) }
                }
            } compactLeading: {
                FlaskMark().frame(width: 18, height: 21).accessibilityLabel(first?.name ?? "Erlen")
            } compactTrailing: {
                if let first { Countdown(row: first).font(.system(.body, design: .rounded, weight: .bold)).frame(maxWidth: 58) }
            } minimal: {
                FlaskMark().frame(width: 18, height: 21).accessibilityLabel(first?.name ?? "Erlen")
            }
        }
    }
}

private struct LockScreenTimers: View {
    let state: TimerActivityState

    var body: some View {
        VStack(alignment: .leading, spacing: 8) {
            ForEach(state.rows) { row in
                HStack(alignment: .top, spacing: 12) {
                    if row.id == state.rows.first?.id { FlaskMark().frame(width: 26, height: 30) } else { Color.clear.frame(width: 26, height: 1) }
                    VStack(alignment: .leading, spacing: 2) {
                        Text(row.name).font(.system(.headline, design: .serif, weight: .bold)).lineLimit(1)
                        TimerLines(row: row, state: state, steps: TimerActivityState.stepsShown(rows: state.rows.count))
                    }
                    Spacer(minLength: 0)
                    Countdown(row: row)
                        .font(.system(state.rows.count == 1 ? .title : .title3, design: .rounded, weight: .bold))
                        .frame(maxWidth: state.rows.count == 1 ? 130 : 96)
                }
                .accessibilityElement(children: .combine)
            }
            if let more = state.more { Text(more).font(.caption).foregroundStyle(Ink.faint) }
        }
        .foregroundStyle(Ink.ink)
        .padding(14)
    }
}

/// When it ends, and the next steps with their times.
private struct TimerLines: View {
    let row: TimerActivityState.Row
    let state: TimerActivityState
    let steps: Int

    var body: some View {
        // iOS draws this again when the first steps have passed, so those are left out then.
        let ahead = row.coming.filter { $0.at > .now }
        VStack(alignment: .leading, spacing: 1) {
            Text(row.line).font(.subheadline).lineLimit(1)
            if !row.coming.isEmpty, ahead.isEmpty, row.until.map({ $0 > .now }) ?? false {
                Text(state.openApp).font(.subheadline)
            }
            ForEach(ahead.prefix(steps), id: \.self) { step in
                Text(step.words).font(.subheadline.weight(.semibold)).monospacedDigit().lineLimit(1)
            }
        }
        .foregroundStyle(Ink.faint)
    }
}

/// The system's own timer text, which runs while the app does not. It stops at zero.
private struct Countdown: View {
    let row: TimerActivityState.Row

    var body: some View {
        if let from = row.from, let until = row.until, from < until {
            Text(timerInterval: from...until, countsDown: true)
                .monospacedDigit()
                .multilineTextAlignment(.trailing)
                .minimumScaleFactor(0.6)
                .lineLimit(1)
        } else if let symbol = row.symbol {
            // The line next to it says the same in words.
            Image(systemName: symbol).accessibilityHidden(true)
        }
    }
}

private extension TimerActivityState {
    /// The first one that still counts, or the first.
    var first: Row? { rows.first { $0.until.map { $0 > .now } ?? true } ?? rows.first }
}
