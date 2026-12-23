import SwiftUI

/// The one way in. Put it in a list that is inside a `NavigationStack` with `notebookPages()`.
struct MyWeekLink: View {
    var body: some View {
        NavigationLink { MyWeekView() } label: { WeekRow(title: Copy.text("week.title"), symbol: "calendar") }
    }
}

/// Getting ready for the PI, on one page.
struct MyWeekView: View {
    @Environment(MyWeek.self) private var week

    var body: some View {
        let text = MyWeekText(mentor: week.mentor)
        List {
            WeekNotice()
            NavigationLink { MeetingsView() } label: {
                WeekRow(
                    title: Copy.text("week.meetings"), symbol: "person.2.wave.2", detail: week.comingMeetings.first.map(text.when))
            }
            .onSheet(row: 0, of: 3)
            NavigationLink { QuestionsView() } label: {
                WeekRow(
                    title: Copy.text("week.pi.title", text.mentorName), symbol: "questionmark.bubble",
                    count: week.openQuestions.count)
            }
            .onSheet(row: 1, of: 3)
            NavigationLink { ToDosView() } label: {
                WeekRow(title: Copy.text("week.toDos"), symbol: "checklist", count: week.openToDos.count)
            }
            .onSheet(row: 2, of: 3)
        }
        .inkList()
        .navigationTitle(Copy.text("week.title"))
    }
}
