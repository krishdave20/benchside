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
        List {
            WeekNotice()
            NavigationLink { QuestionsView() } label: {
                WeekRow(
                    title: Copy.text("week.pi.title", MyWeekText(mentor: week.mentor).mentorName),
                    symbol: "questionmark.bubble", count: week.openQuestions.count)
            }
            .onSheet()
        }
        .inkList()
        .navigationTitle(Copy.text("week.title"))
    }
}
