import SwiftUI

/// Everything they asked to be reminded of.
struct ReminderSheet: View {
    @Environment(ReminderBook.self) private var book
    @Environment(\.openURL) private var openURL
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @State private var editing: PlannedReminder?
    @State private var offer: UndoOffer?
    private let text = ReminderText()

    var body: some View {
        PlanSheet(title: Copy.text("remind.title")) {
            // Every minute, so one that is over says so.
            TimelineView(.everyMinute) { moment in
                let items = book.list.inOrder(at: moment.date)
                VStack(alignment: .leading, spacing: 16) {
                    if items.isEmpty { Text(Copy.text("remind.empty")).foregroundStyle(Look.faintInk) } else { notice }
                    ForEach(items) { row($0, at: moment.date) }
                    Button { editing = .tomorrowAtNine() } label: {
                        Label(Copy.text("remind.add"), systemImage: "plus").frame(maxWidth: .infinity)
                    }
                    .buttonStyle(InkButtonStyle(isProminent: true))
                }
                .animation(reduceMotion ? nil : .snappy, value: items)
            }
        }
        .offersUndo($offer)
        .sheet(item: $editing) { item in
            ReminderEditor(item: item, isNew: !book.list.items.contains { $0.id == item.id })
        }
    }

    @ViewBuilder private var notice: some View {
        if let notice = book.notice {
            VStack(alignment: .leading, spacing: 10) {
                ProblemLabel(text: text.notice(notice))
                if notice == .notificationsOff {
                    Button(Copy.text("thaw.settings")) { URL(string: UIApplication.openSettingsURLString).map { openURL($0) } }
                        .buttonStyle(InkButtonStyle())
                }
            }
            .sketchCard()
        }
    }

    private func row(_ item: PlannedReminder, at date: Date) -> some View {
        HStack(alignment: .top) {
            Button { editing = item } label: {
                VStack(alignment: .leading, spacing: 4) {
                    Text(item.words).font(Look.title(.headline))
                    ForEach(text.lines(item, at: date), id: \.self) { Text($0).font(.subheadline).foregroundStyle(Look.faintInk) }
                }
                .monospacedDigit()
                .multilineTextAlignment(.leading)
                .frame(maxWidth: .infinity, minHeight: 48, alignment: .leading)
                .contentShape(Rectangle())
            }
            .buttonStyle(.plain)
            .accessibilityHint(Copy.text("remind.edit.hint"))
            Button {
                guard let removed = book.remove(item.id) else { return }
                offer = UndoOffer(words: Copy.text("leave.deleted", item.words)) { book.restore(removed) }
            } label: {
                Image(systemName: "xmark").font(.footnote.bold()).foregroundStyle(Look.faintInk)
                    .frame(width: 44, height: 44).contentShape(Rectangle())
            }
            .buttonStyle(.plain)
            .accessibilityLabel(Copy.text("thaw.remove", item.words))
        }
        .sketchCard()
    }
}

/// One reminder, or a time course: the same page with a switch.
struct ReminderEditor: View {
    @State var item: PlannedReminder
    let isNew: Bool
    @Environment(ReminderBook.self) private var book
    @Environment(\.dismiss) private var dismiss
    @State private var problem: String?
    @FocusState private var isTyping: Bool
    private let text = ReminderText()

    var body: some View {
        PlanSheet(title: Copy.text(isNew ? "remind.add" : "remind.edit"), done: save) {
            TextField(Copy.text("remind.words"), text: $item.words, prompt: Text(Copy.text("remind.words.prompt")).foregroundStyle(Look.faintInk), axis: .vertical)
                .focused($isTyping)
                .inkField(isFocused: isTyping)
            VStack(alignment: .leading, spacing: 14) {
                DatePicker(Copy.text(item.gap == nil ? "remind.when" : "remind.first"), selection: $item.at)
                Toggle(Copy.text("remind.repeats"), isOn: repeats)
                if let gap = item.gap, let times = item.times {
                    Stepper(Copy.text("remind.hours", String(gap / 3600)), value: hours, in: 0...168)
                    Stepper(Copy.text("remind.minutes", String(gap % 3600 / 60)), value: minutes, in: 0...55, step: 5)
                    Stepper(Copy.text("remind.times", String(times)), value: count, in: PlannedReminder.timesRange)
                    Text(Copy.text("remind.last", text.time(item.last, on: .now))).foregroundStyle(Look.faintInk)
                }
            }
            .monospacedDigit()
            .sketchCard()
            if let problem { ProblemLabel(text: problem) }
        }
        .onAppear { isTyping = isNew }
        .onChange(of: item) { problem = nil }
        .sensoryFeedback(.warning, trigger: problem) { _, new in new != nil }
    }

    private var repeats: Binding<Bool> {
        Binding { item.gap != nil } set: { isOn in (item.gap, item.times) = isOn ? (3600, 6) : (nil, nil) }
    }
    private var hours: Binding<Int> {
        Binding { (item.gap ?? 0) / 3600 } set: { setGap($0 * 3600 + (item.gap ?? 0) % 3600) }
    }
    private var minutes: Binding<Int> {
        Binding { (item.gap ?? 0) % 3600 / 60 } set: { setGap((item.gap ?? 0) / 3600 * 3600 + $0 * 60) }
    }
    private var count: Binding<Int> { Binding { item.times ?? 2 } set: { item.times = $0 } }

    private func setGap(_ seconds: Int) {
        item.gap = min(max(seconds, PlannedReminder.gapRange.lowerBound), PlannedReminder.gapRange.upperBound)
    }

    private func save() -> Bool {
        // Nothing was written, so there is nothing to keep.
        if isNew, item.words.isBlank { return true }
        let key = item.words.isBlank ? "remind.noWords" : item.last <= .now ? "remind.past" : nil
        if let key {
            problem = Copy.text(key)
            AccessibilityNotification.Announcement(Copy.text(key)).post()
            return false
        }
        // The page closes at once. The question about notifications comes up over the list.
        Task { await book.save(item) }
        return true
    }
}

extension PlannedReminder {
    /// What a new one starts as.
    static func tomorrowAtNine(from date: Date = .now, calendar: Calendar = .current) -> PlannedReminder {
        let nine = calendar.date(byAdding: .day, value: 1, to: calendar.startOfDay(for: date))
            .flatMap { calendar.date(bySettingHour: 9, minute: 0, second: 0, of: $0) }
        return PlannedReminder(words: "", at: nine ?? date.addingTimeInterval(24 * 60 * 60))
    }
}

struct ReminderText {
    func time(_ date: Date, on day: Date) -> String {
        // A weekday says which day only within the week.
        date.timeIntervalSince(day) < 6 * 24 * 60 * 60 && date.timeIntervalSince(day) > -24 * 60 * 60
            ? PlanText().time(date, on: day)
            : date.formatted(.dateTime.month(.abbreviated).day().hour().minute())
    }

    func lines(_ item: PlannedReminder, at date: Date) -> [String] {
        guard let next = item.next(after: date) else { return [Copy.text("remind.over", time(item.last, on: date))] }
        guard let gap = item.gap else { return [time(next, on: date)] }
        let count = item.moments.count, left = item.moments.count { $0 > date }
        return [
            Copy.text("remind.next", time(next, on: date), String(count - left + 1), String(count)),
            Copy.text("remind.every", length(gap), time(item.last, on: date)),
        ]
    }

    func body(_ alert: ReminderList.Alert) -> String {
        alert.count == 1 ? Copy.text("remind.alert") : Copy.text("remind.alert.number", String(alert.number), String(alert.count))
    }

    func notice(_ notice: ReminderBook.Notice) -> String {
        switch notice {
        case .notificationsOff: Copy.text("remind.off")
        case .notAsked: Copy.text("remind.notAsked")
        case .refused: Copy.text("remind.refused")
        case .later(let count): ProtocolText().counted("remind.later", count)
        }
    }

    /// One line for the plan and for Coming up.
    @MainActor func status(_ book: ReminderBook) -> String {
        guard let next = book.next else { return Copy.text("remind.none") }
        return Copy.text("remind.status", time(next.at, on: .now), next.item.words)
    }

    private func length(_ seconds: Int) -> String {
        let (hours, minutes) = (seconds / 3600, seconds % 3600 / 60)
        return [hours > 0 ? Copy.text("remind.h", String(hours)) : nil, minutes > 0 ? Copy.text("plan.minutes", String(minutes)) : nil]
            .compactMap(\.self).joined(separator: " ")
    }
}
