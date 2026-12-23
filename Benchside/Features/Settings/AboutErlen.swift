import SwiftUI

/// Who Erlen is, in the words of the website.
struct AboutErlen: View {
    private enum Part: String, CaseIterable, Identifiable {
        case name, parents, goodAt, badAt, dislikes, privacy, use
        var id: Self { self }
    }

    var body: some View {
        SettingsScroll(title: "settings.about") {
            Labware(kind: .flask, mood: .happy).frame(height: 130).lands().frame(maxWidth: .infinity)
            RuledRows(items: Part.allCases) { part in
                SettingsText(
                    title: Copy.text("about.\(part.rawValue)"), text: Copy.text("about.\(part.rawValue).body"))
            }
            NavigationLink(Copy.text("credits.title")) { CreditsPage() }.buttonStyle(InkButtonStyle())
            if let policy = AppFacts.privacyPolicy {
                Link(Copy.text("about.policy"), destination: policy)
                    .buttonStyle(InkButtonStyle())
                    .accessibilityHint(Copy.text("settings.website.hint"))
            }
        }
    }
}
