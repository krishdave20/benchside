import SwiftUI

extension FunExtra {
    var symbol: String {
        switch self {
        case .diary: "book.closed"
        case .weather: "cloud.sun"
        case .friends: "person.3"
        case .bingo: "square.grid.3x3"
        case .game: "circle.dotted"
        case .tips: "drop"
        case .excuses: "text.bubble"
        case .stamp: "checkmark.seal"
        case .sendOff: "leaf"
        }
    }

    /// The other two are on the page itself.
    var hasPage: Bool { self != .diary && self != .weather }
}

/// Everything that is only here for fun, and only what is turned on.
struct FunPage: View {
    var extras = Extras.shared
    private var shown: [FunExtra] { extras.shown(in: .fun) }

    var body: some View {
        SettingsScroll(title: "extras.fun") {
            if shown.contains(.weather) { SettingsSection(title: "fun.weather") { WeatherCard() } }
            if shown.contains(.diary) { SettingsSection(title: "fun.diary") { DiaryCard() } }
            let pages = shown.filter(\.hasPage)
            if !pages.isEmpty {
                RuledRows(items: pages) { extra in
                    NavigationLink(value: extra) {
                        InkRow(title: Copy.text("fun.\(extra.rawValue)"), symbol: extra.symbol, inset: 4)
                    }
                }
                .buttonStyle(PressStyle())
            }
            if shown.isEmpty { Text(Copy.text("extras.none")) }
        }
        .navigationDestination(for: FunExtra.self) { extra in
            switch extra {
            case .friends: FriendsPage()
            case .bingo: BingoPage()
            case .game: RotorGamePage()
            case .tips: TipJarPage()
            case .excuses: ExcusePage()
            case .stamp: StampPage()
            case .sendOff: SendOffPage()
            // On the page itself, so nothing links to them.
            case .diary: SettingsScroll(title: "fun.diary") { DiaryCard() }
            case .weather: SettingsScroll(title: "fun.weather") { WeatherCard() }
            }
        }
    }
}

/// Always says that it is made up.
private struct WeatherCard: View {
    var body: some View {
        // The date is asked for each time, so the line changes after midnight.
        VStack(alignment: .leading, spacing: 8) {
            Text(Copy.text("fun.weather.line.\(LabWeather.line(on: .now))")).font(Look.title(.title3))
            Text(Copy.text("fun.weather.madeUp")).font(.subheadline).foregroundStyle(Look.faintInk)
        }
        .sketchCard()
        .accessibilityElement(children: .combine)
    }
}

/// Today in his bubble, and the days before under it. It is worked out from the record each time and
/// never written into it.
private struct DiaryCard: View {
    @Environment(SessionLog.self) private var log

    var body: some View {
        let entries = log.everyEntry
        let today = DiaryDay(entries, on: .now)
        let before = (1...7).compactMap { Calendar.current.date(byAdding: .day, value: -$0, to: .now) }
            .map { DiaryDay(entries, on: $0) }.filter { $0.most != nil }
        VStack(spacing: 14) {
            SpeechBubble(words: words(today))
            Labware(kind: .flask, mood: .happy).frame(height: 110)
            if !before.isEmpty {
                VStack(alignment: .leading, spacing: 12) {
                    ForEach(before, id: \.day) { day in
                        VStack(alignment: .leading, spacing: 2) {
                            Text(day.day.formatted(.dateTime.weekday(.wide).day().month())).font(.subheadline.weight(.semibold))
                            Text(words(day)).font(.system(.body, design: .serif))
                        }
                        .accessibilityElement(children: .combine)
                    }
                }
                .sketchCard()
            }
        }
        .frame(maxWidth: .infinity)
    }

    private func words(_ day: DiaryDay) -> String {
        guard let most = day.most else { return Copy.text("meet.diary.quiet") }
        return Copy.text("meet.diary.\(most.kind.rawValue).\(day.line())", String(most.count))
    }
}

extension SessionLog {
    /// Everything written down, each once, in a session or not.
    var everyEntry: [LogEntry] {
        let inSessions = all.flatMap(\.entries)
        let known = Set(inSessions.map(\.id))
        return inSessions + notes.filter { !known.contains($0.id) }
    }
}
