import SwiftUI

/// What changed, newest first. A new entry goes at the top, once the change has landed.
enum News: String, CaseIterable, Identifiable {
    case topics, deleting, locations, protocols, voice, settings, sessions, stocks

    var id: String { rawValue }
}

struct NewsPage: View {
    var body: some View {
        SettingsScroll(title: "settings.news") {
            RuledRows(items: News.allCases) { entry in
                SettingsText(title: Copy.text("news.\(entry.rawValue)"), text: Copy.text("news.\(entry.rawValue).body"))
            }
        }
    }
}
