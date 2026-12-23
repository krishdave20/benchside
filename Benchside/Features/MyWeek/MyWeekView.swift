import SwiftUI

/// Getting ready for the PI, on one page. It is a divider in the Notebook, so it has no
/// `NavigationStack` of its own.
struct MyWeekView: View {
    @Environment(MyWeek.self) private var week

    var body: some View {
        let text = MyWeekText(mentor: week.mentor)
        List {
            WeekNotice()
            CatchUpCard().onPage()
            NavigationLink { MeetingsView() } label: {
                WeekRow(
                    title: Copy.text("week.meetings"), symbol: "person.2.wave.2", detail: week.comingMeetings.first.map(text.when))
            }
            .onSheet(row: 0, of: 5)
            NavigationLink { QuestionsView() } label: {
                WeekRow(
                    title: Copy.text("week.pi.title", text.mentorName), symbol: "questionmark.bubble",
                    count: week.openQuestions.count)
            }
            .onSheet(row: 1, of: 5)
            NavigationLink { ToDosView() } label: {
                WeekRow(title: Copy.text("week.toDos"), symbol: "checklist", count: week.openToDos.count)
            }
            .onSheet(row: 2, of: 5)
            NavigationLink { BrainDumpView() } label: { WeekRow(title: Copy.text("week.dump"), symbol: "cloud.rain") }
                .onSheet(row: 3, of: 5)
            NavigationLink { MethodsList() } label: { WeekRow(title: Copy.text("week.methods"), symbol: "doc.text") }
                .onSheet(row: 4, of: 5)
        }
        .inkList()
        .navigationTitle(Copy.text("week.title"))
    }
}
