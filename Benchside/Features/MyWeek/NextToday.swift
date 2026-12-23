import SwiftUI

/// The one thing from "Coming up" that is worth a line during a session.
enum NextToday: Equatable {
    case meeting(LabMeeting)
    case reminder(String, at: Date)
    case toDos(Int)

    /// The soonest with a time that is still to come today. Then a meeting today without a time, and
    /// then the open to-dos. Nil if there is nothing.
    init?(meetings: [LabMeeting], reminder: (words: String, at: Date)?, toDos: Int, now: Date, zone: TimeZone = .current) {
        var calendar = Calendar(identifier: .gregorian)
        calendar.timeZone = zone
        let today = meetings.filter { calendar.isDate($0.day.date(in: zone), inSameDayAs: now) }
        var timed = today.compactMap { meeting in meeting.start(in: zone).map { (at: $0, what: NextToday.meeting(meeting)) } }
        if let reminder { timed.append((reminder.at, .reminder(reminder.words, at: reminder.at))) }
        let next = timed.filter { $0.at >= now && calendar.isDate($0.at, inSameDayAs: now) }.min { $0.at < $1.at }?.what
        if let next {
            self = next
        } else if let meeting = today.first(where: { $0.minute == nil }) {
            self = .meeting(meeting)
        } else if toDos > 0 {
            self = .toDos(toDos)
        } else {
            return nil
        }
    }

    var symbol: String {
        switch self {
        case .meeting: "person.2.wave.2"
        case .reminder: "bell"
        case .toDos: "checklist"
        }
    }

    var words: String {
        func time(_ date: Date) -> String { date.formatted(date: .omitted, time: .shortened) }
        switch self {
        case .meeting(let meeting):
            let kind = Copy.text("week.meeting.kind.\(meeting.kind.rawValue)")
            return meeting.start().map { Copy.text("week.today", kind, time($0)) } ?? Copy.text("week.today.noTime", kind)
        case .reminder(let words, let at): return Copy.text("week.today", words, time(at))
        case .toDos(let count): return SessionText().count("week.coming.toDos", count)
        }
    }
}

/// One quiet line under the time at the bench. It takes no room when there is nothing to say.
struct NextTodayLine: View {
    @Environment(MyWeek.self) private var week
    @Environment(ReminderBook.self) private var reminders
    @State private var isReminding = false

    var body: some View {
        let reminder = reminders.next.map { (words: $0.item.words, at: $0.at) }
        // A stack, so the reminders stay open when the line itself goes.
        VStack(spacing: 0) {
            if let next = NextToday(meetings: week.comingMeetings, reminder: reminder, toDos: week.openToDos.count, now: week.now()) {
                switch next {
                case .meeting(let meeting): NavigationLink { MeetingView(id: meeting.id) } label: { line(next) }
                case .reminder: Button { isReminding = true } label: { line(next) }
                case .toDos: NavigationLink { ToDosView() } label: { line(next) }
                }
            }
        }
        .buttonStyle(.plain)
        .sheet(isPresented: $isReminding) { ReminderSheet() }
    }

    private func line(_ next: NextToday) -> some View {
        HStack(spacing: 8) {
            Image(systemName: next.symbol).accessibilityHidden(true)
            Text(next.words).lineLimit(2).multilineTextAlignment(.leading)
            Image(systemName: "chevron.forward").imageScale(.small).accessibilityHidden(true)
            Spacer(minLength: 0)
        }
        .font(.subheadline)
        .monospacedDigit()
        .foregroundStyle(Look.faintInk)
        .frame(minHeight: 44)
        .contentShape(Rectangle())
    }
}
