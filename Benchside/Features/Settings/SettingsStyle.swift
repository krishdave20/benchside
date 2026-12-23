import SwiftUI

/// A section title in the textbook face, as written and not in capitals.
struct SettingsHeader: View {
    let key: String
    init(_ key: String) { self.key = key }

    var body: some View {
        Text(Copy.text(key)).font(Look.title(.headline)).foregroundStyle(Look.ink).textCase(nil)
    }
}

/// A short title with a line or two under it. Rows like this share one sheet.
struct SettingsText: View {
    let title: String
    let text: String

    var body: some View {
        VStack(alignment: .leading, spacing: 4) {
            Text(title).font(Look.title(.headline))
            Text(text).font(.subheadline)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .padding(.vertical, 6)
        .accessibilityElement(children: .combine)
    }
}

extension View {
    /// A list on the notebook page. The first page and the ones it opens all have this look.
    func settingsPage(_ title: String) -> some View {
        foregroundStyle(Look.ink)
            .scrollContentBackground(.hidden)
            .background { PageBackground() }
            .navigationTitle(Copy.text(title))
            .navigationBarTitleDisplayMode(.inline)
    }

    /// For a row that sits on the page itself, with no sheet under it.
    func onThePage() -> some View {
        listRowBackground(Color.clear)
            .listRowSeparator(.hidden)
            .listRowInsets(EdgeInsets())
    }
}
