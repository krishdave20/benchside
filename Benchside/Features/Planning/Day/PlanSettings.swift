import SwiftUI

/// When the day starts and ends, and lunch.
struct PlanSettings: View {
    let book: DayBook

    var body: some View {
        VStack(alignment: .leading, spacing: 14) {
            DatePicker(Copy.text("plan.start"), selection: start, displayedComponents: .hourAndMinute)
            Toggle(Copy.text("plan.lunch"), isOn: hasLunch)
            if let lunch = book.plan.lunch {
                DatePicker(Copy.text("plan.lunch.at"), selection: lunchTime(lunch), displayedComponents: .hourAndMinute)
                Stepper(value: length(lunch), in: 10...120, step: 5) {
                    HStack {
                        Text(Copy.text("plan.lunch.length"))
                        Spacer()
                        Text(Copy.text("plan.minutes", String(lunch.minutes))).font(Look.number(.body)).monospacedDigit()
                            .accessibilityLabel(PlanText().spokenMinutes(lunch.minutes * 60))
                    }
                }
            }
            Toggle(Copy.text("plan.leave"), isOn: leaves)
            if let leave = book.plan.leave {
                DatePicker(
                    Copy.text("plan.leave.at"), selection: clock(leave) { new in book.replan { $0.leave = new } },
                    displayedComponents: .hourAndMinute)
            }
        }
        .sketchCard()
    }

    // Opens on the hour the plan ends, or on now if nothing is planned.
    private var leaves: Binding<Bool> {
        Binding { book.plan.leave != nil } set: { isOn in
            let day = book.day(at: .now)
            // Whatever crosses midnight says nothing about when to go home.
            let end = min(day.date(day.plan.end), book.nextDay.addingTimeInterval(-3600))
            let hour = Calendar.current.component(.hour, from: end)
            book.replan { $0.leave = isOn ? min(23, hour + 1) * 60 : nil }
        }
    }

    private var start: Binding<Date> { Binding { book.plan.startsAt } set: { new in book.replan { $0.startsAt = new } } }

    private var hasLunch: Binding<Bool> {
        Binding { book.plan.lunch != nil } set: { isOn in
            book.replan { $0.lunch = isOn ? DayPlan(startsAt: .now).lunch : nil }
        }
    }

    private func lunchTime(_ lunch: DayPlan.Lunch) -> Binding<Date> {
        clock(lunch.start) { new in book.replan { $0.lunch?.start = new } }
    }

    /// A time of day kept as minutes after midnight, for a picker that wants a date.
    private func clock(_ minutes: Int, _ set: @escaping (Int) -> Void) -> Binding<Date> {
        let calendar = Calendar.current
        return Binding {
            calendar.date(bySettingHour: minutes / 60, minute: minutes % 60, second: 0, of: book.plan.startsAt) ?? book.plan.startsAt
        } set: { new in
            let parts = calendar.dateComponents([.hour, .minute], from: new)
            set((parts.hour ?? 0) * 60 + (parts.minute ?? 0))
        }
    }

    private func length(_ lunch: DayPlan.Lunch) -> Binding<Int> {
        Binding { lunch.minutes } set: { new in book.replan { $0.lunch?.minutes = new } }
    }
}
