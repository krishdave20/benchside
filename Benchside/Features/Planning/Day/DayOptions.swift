import SwiftUI

/// Everything about the day that is not a line of it.
struct DayOptions: View {
    @Environment(DayBook.self) private var book
    @Environment(LeavingBook.self) private var leaving
    @Environment(ThawBook.self) private var thaw
    @Environment(ReminderBook.self) private var reminders
    @State private var open: Page?

    private enum Page: String, Identifiable {
        case pick, reminders, leaving, thaw, leads, shared
        var id: Self { self }
    }

    var body: some View {
        let day = book.day(at: .now)
        PlanSheet(title: Copy.text("day.options")) {
            PlanSettings(book: book)
            let meetings = day.shownMeetings
            if !meetings.isEmpty {
                VStack(alignment: .leading, spacing: 14) {
                    Text(Copy.text("calendar.plan.title")).font(Look.title(.headline)).accessibilityAddTraits(.isHeader)
                    ForEach(meetings) { MeetingToggle(meeting: $0, day: day) }
                    Text(Copy.text("calendar.plan.detail")).font(.footnote).foregroundStyle(Look.faintInk)
                }
                .sketchCard()
            }
            let count = leaving.list.items.count
            if !book.choices.isEmpty { link(Copy.text("plan.pick.title"), Copy.text("day.pick"), .pick) }
            link(Copy.text("remind.title"), ReminderText().status(reminders), .reminders)
            link(
                Copy.text("leave.title"), count == 0 ? Copy.text("leave.count.none") : ProtocolText().counted("leave.count", count), .leaving)
            link(Copy.text("thaw.title"), ThawReminderText().status(thaw), .thaw)
            link(Copy.text("prep.leads"), Copy.text("prep.leads.detail"), .leads)
            if !book.sharedWork(day).isEmpty { link(Copy.text("batch.title"), Copy.text("batch.detail"), .shared) }
        }
        .sheet(item: $open) { page in
            switch page {
            case .pick: PlanPicker()
            case .reminders: ReminderSheet()
            case .leaving: LeavingEditor()
            case .thaw: ThawSheet()
            case .leads: PlanSheet(title: Copy.text("prep.leads")) { ReadyLeadRows() }
            case .shared: SharedWorkSheet()
            }
        }
    }

    private func link(_ title: String, _ detail: String, _ page: Page) -> some View { PlanLink(title: title, detail: detail) { open = page } }
}

/// What more than one protocol asks for, so it may only have to be made once.
private struct SharedWorkSheet: View {
    @Environment(DayBook.self) private var book

    var body: some View {
        let day = book.day(at: .now)
        PlanSheet(title: Copy.text("batch.title")) {
            ForEach(book.sharedWork(day), id: \.self) { item in
                VStack(alignment: .leading, spacing: 2) {
                    Text(item.name).font(Look.title(.headline))
                    ForEach(Array(item.uses.enumerated()), id: \.offset) { _, use in line(use, day.name(use.id) ?? "") }
                }
                .accessibilityElement(children: .combine)
                .sketchCard()
            }
            Text(Copy.text("batch.check")).font(.footnote).foregroundStyle(Look.faintInk)
        }
    }

    @ViewBuilder private func line(_ use: SharedWork.Use, _ name: String) -> some View {
        let amount = use.material.map { ProtocolText().material($0) } ?? ""
        if amount.isEmpty {
            Text(name).foregroundStyle(Look.faintInk)
        } else {
            let spoken = use.material.map { ProtocolText().material($0, spoken: true) } ?? ""
            Text(Copy.text("break.step", name, amount)).monospacedDigit().foregroundStyle(Look.faintInk)
                .accessibilityLabel(Copy.text("break.step", name, spoken))
        }
    }
}
