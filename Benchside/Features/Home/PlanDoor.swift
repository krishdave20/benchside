import SwiftUI

/// The way into the day, on the Bench. It says what is next, or only what it is if nothing was planned.
struct PlanDoor: View {
    @Environment(DayBook.self) private var book

    var body: some View {
        TimelineView(.everyMinute) { moment in
            NavigationLink(value: HomePage.plan) {
                Label(DayTalk(book: book).nextLine(at: moment.date) ?? Copy.text("plan.title"), systemImage: "calendar.day.timeline.left")
                    .lineLimit(3)
                    .frame(maxWidth: .infinity)
            }
            .buttonStyle(InkButtonStyle())
            .accessibilityHint(Copy.text("plan.title"))
        }
    }
}
