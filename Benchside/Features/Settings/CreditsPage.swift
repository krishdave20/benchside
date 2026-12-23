import SwiftUI

/// Whose work is in the app, with their licenses in full, as those licenses ask.
struct CreditsPage: View {
    enum License: String, CaseIterable, Identifiable {
        case apache = "License-Apache"
        case runtime = "License-OnnxRuntime"
        case notices = "Notices-OnnxRuntime"
        var id: Self { self }

        /// Line by line, so a long one can be shown a screen at a time.
        var lines: [String] {
            guard let url = Bundle.main.url(forResource: rawValue, withExtension: "txt"),
                let text = try? String(contentsOf: url, encoding: .utf8) else { return [] }
            return text.components(separatedBy: .newlines)
        }

        var title: String { Copy.text("credits.\(self)") }
    }

    var body: some View {
        SettingsScroll(title: "credits.title") {
            Text(Copy.text("credits.voices")).sketchCard()
            RuledRows(items: License.allCases) { license in
                NavigationLink { LicenseText(license: license) } label: {
                    HStack {
                        Text(license.title).fontWeight(.semibold)
                        Spacer(minLength: 12)
                        Image(systemName: "chevron.forward").foregroundStyle(Look.faintInk).accessibilityHidden(true)
                    }
                    .frame(minHeight: 48)
                    .contentShape(Rectangle())
                }
            }
            .buttonStyle(PressStyle())
        }
    }
}

private struct LicenseText: View {
    let license: CreditsPage.License
    @State private var lines: [String] = []

    var body: some View {
        ScrollView {
            LazyVStack(alignment: .leading, spacing: 2) {
                ForEach(lines.indices, id: \.self) { Text(lines[$0]).font(.footnote) }
            }
            .padding(20)
        }
        .background { PageBackground() }
        .navigationTitle(license.title)
        .navigationBarTitleDisplayMode(.inline)
        .task { lines = license.lines }
    }
}
