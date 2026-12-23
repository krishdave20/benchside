import SwiftUI

/// The switch, then every calendar on the iPhone, to tick the ones that count.
struct CalendarsPage: View {
    @State private var hasFailed = false
    @Environment(CalendarBook.self) private var book

    var body: some View {
        SettingsScroll(title: "settings.calendars") {
            VStack(alignment: .leading, spacing: 16) {
                Text(Copy.text("calendar.what"))
                Toggle(isOn: isOn) { Text(Copy.text("calendar.switch")).font(.headline) }
                    .tint(Look.accent)
                    .frame(minHeight: 44)
                Text(Copy.text("calendar.switch.detail")).font(.subheadline).foregroundStyle(Look.faintInk)
            }
            .sketchCard()
            if book.isBlocked { CalendarBlocked() }
            if book.isOn, book.access == .full { calendars }
            SettingsSection(title: "calendar.help") {
                VStack(alignment: .leading, spacing: 14) {
                    ForEach(1...4, id: \.self) { Text(Copy.text("calendar.help.\($0)")) }
                }
                .sketchCard()
            }
        }
        .task { await book.refresh() }
        .alert(Copy.text("calendar.off.failed"), isPresented: $hasFailed) {
            Button(Copy.text("account.close"), role: .cancel) {}
        }
    }

    private var isOn: Binding<Bool> {
        Binding { book.isOn } set: { isOn in
            if isOn { Task { await book.turnOn() } } else { hasFailed = !book.turnOff() }
        }
    }

    @ViewBuilder private var calendars: some View {
        SettingsSection(title: "calendar.pick") {
            Text(Copy.text(book.accounts.isEmpty ? "calendar.none" : "calendar.pick.detail"))
            ForEach(book.accounts) { account in
                VStack(alignment: .leading, spacing: 10) {
                    Text(account.name.nilIfBlank ?? Copy.text("calendar.account.unnamed"))
                        .font(Look.title(.headline)).accessibilityAddTraits(.isHeader)
                    InkSheet(items: account.calendars, hasIcon: false) { calendar in
                        PickRow(title: calendar.name, isPicked: book.ticked.contains(calendar.id)) {
                            Task { await book.toggle(calendar.id) }
                        }
                    }
                }
            }
        }
    }
}

/// Why nothing can be read, and what to do about it.
struct CalendarBlocked: View {
    @Environment(CalendarBook.self) private var book
    @Environment(\.openURL) private var openURL

    var body: some View {
        VStack(alignment: .leading, spacing: 14) {
            ProblemLabel(text: Copy.text("calendar.blocked"))
            Text(Copy.text(reason))
            if book.access == .notAsked {
                Button(Copy.text("calendar.ask")) { Task { await book.turnOn() } }.buttonStyle(InkButtonStyle())
            } else {
                Button(Copy.text("calendar.openSettings")) {
                    if let url = URL(string: UIApplication.openSettingsURLString) { openURL(url) }
                }
                .buttonStyle(InkButtonStyle())
            }
        }
        .sketchCard()
    }

    private var reason: String {
        switch book.access {
        case .addOnly: "calendar.blocked.addOnly"
        case .restricted: "calendar.blocked.restricted"
        case .notAsked: "calendar.blocked.notAsked"
        default: "calendar.blocked.denied"
        }
    }
}
