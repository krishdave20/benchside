import SwiftUI

/// Marks what is frozen for each protocol in the plan, and sets the reminder.
struct ThawSheet: View {
    @Environment(ThawBook.self) private var thaw
    @Environment(\.openURL) private var openURL
    @State private var writing: WordsRequest?
    @State private var offer: UndoOffer?

    var body: some View {
        let rows = thaw.protocols
        PlanSheet(title: Copy.text("thaw.title")) {
            VStack(alignment: .leading, spacing: 14) {
                Toggle(Copy.text("thaw.on"), isOn: Binding { thaw.list.isOn } set: { isOn in Task { await thaw.setOn(isOn) } })
                if thaw.list.isOn {
                    DatePicker(Copy.text("thaw.time"), selection: time, displayedComponents: .hourAndMinute)
                    status
                }
            }
            .sketchCard()
            Text(Copy.text(rows.isEmpty ? "thaw.noPlan" : "thaw.hint")).foregroundStyle(Look.faintInk)
            ForEach(rows) { card($0) }
        }
        .offersUndo($offer)
        .asksForWords($writing)
    }

    @ViewBuilder private var status: some View {
        if thaw.notice == .notificationsOff {
            ProblemLabel(text: Copy.text("thaw.off"))
            Button(Copy.text("thaw.settings")) { URL(string: UIApplication.openSettingsURLString).map { openURL($0) } }
                .buttonStyle(InkButtonStyle())
        } else if thaw.notice == .refused {
            ProblemLabel(text: Copy.text("thaw.refused"))
        } else if thaw.notice == .notAsked {
            ProblemLabel(text: Copy.text("thaw.notAsked"))
        } else {
            Text(ThawReminderText().status(thaw)).foregroundStyle(Look.faintInk)
        }
    }

    private var time: Binding<Date> {
        let calendar = Calendar.current
        let minutes = thaw.list.time
        return Binding {
            calendar.date(bySettingHour: minutes / 60, minute: minutes % 60, second: 0, of: .now) ?? .now
        } set: { new in
            let parts = calendar.dateComponents([.hour, .minute], from: new)
            thaw.change { $0.time = (parts.hour ?? 0) * 60 + (parts.minute ?? 0) }
        }
    }

    private func card(_ row: DayBook.Row) -> some View {
        VStack(alignment: .leading, spacing: 6) {
            Text(row.name).font(Look.title(.headline)).accessibilityAddTraits(.isHeader)
            ForEach(row.materials) { material in
                let isMarked = thaw.list.isMarked(material.id, in: row.id)
                Button { thaw.change { $0.toggle(material, in: row.id) } } label: {
                    Label(material.name, systemImage: isMarked ? "checkmark.circle.fill" : "circle")
                        .frame(maxWidth: .infinity, minHeight: 48, alignment: .leading)
                        .contentShape(Rectangle())
                }
                .buttonStyle(.plain)
                .accessibilityAddTraits(isMarked ? .isSelected : [])
                .sensoryFeedback(.selection, trigger: isMarked)
            }
            ForEach(thaw.list.items(for: row.id).filter { $0.material == nil }) { item in
                HStack {
                    Label(item.words, systemImage: "checkmark.circle.fill").frame(maxWidth: .infinity, alignment: .leading)
                    Button {
                        guard let removed = thaw.change({ $0.remove(item.id) }) else { return }
                        offer = UndoOffer(words: Copy.text("leave.deleted", item.words)) { thaw.change { $0.restore(removed) } }
                    } label: {
                        Image(systemName: "xmark").font(.footnote.bold()).foregroundStyle(Look.faintInk)
                            .frame(width: 44, height: 44).contentShape(Rectangle())
                    }
                    .buttonStyle(.plain)
                    .accessibilityLabel(Copy.text("thaw.remove", item.words))
                }
            }
            Button {
                writing = WordsRequest(title: Copy.text("thaw.add"), about: row.name) { words in thaw.change { $0.add(words, to: row.id) } }
            } label: { Label(Copy.text("thaw.add"), systemImage: "plus").frame(maxWidth: .infinity) }
                .buttonStyle(InkButtonStyle())
        }
        .sketchCard()
    }
}

@MainActor struct ThawReminderText {
    /// One line on where the reminder stands.
    func status(_ thaw: ThawBook) -> String {
        guard thaw.list.isOn else { return Copy.text("thaw.status.off") }
        if let reminder = thaw.reminder { return Copy.text("thaw.status.set", PlanText().time(reminder.date, on: .now)) }
        return Copy.text(thaw.isTooLate ? "thaw.status.late" : "thaw.status.none")
    }
}
