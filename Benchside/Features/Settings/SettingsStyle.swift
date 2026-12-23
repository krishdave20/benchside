import SwiftUI

enum SettingsStyle {
    static let margin: CGFloat = 20
}

/// Rows between strong ink rules, like the table about Erlen on the website.
struct RuledRows<Item: Identifiable, Row: View>: View {
    let items: [Item]
    @ViewBuilder let row: (Item) -> Row

    var body: some View {
        VStack(spacing: 0) {
            rule
            ForEach(items) { item in
                row(item)
                rule
            }
        }
    }

    private var rule: some View { Look.ink.frame(height: Look.line).accessibilityHidden(true) }
}

/// A page of settings: sheets on the notebook page, with room between them.
struct SettingsScroll<Content: View>: View {
    let title: String
    @ViewBuilder let content: Content

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 44) { content }
                .padding(SettingsStyle.margin)
        }
        .background { PageBackground() }
        .foregroundStyle(Look.ink)
        .navigationTitle(Copy.text(title))
        .navigationBarTitleDisplayMode(.inline)
    }
}

/// A title with a sheet under it.
struct SettingsSection<Content: View>: View {
    private let words: String
    private let content: Content

    init(title: String, @ViewBuilder content: () -> Content) { self.init(words: Copy.text(title), content: content) }

    /// For a title that somebody typed.
    init(words: String, @ViewBuilder content: () -> Content) {
        self.words = words
        self.content = content()
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 14) {
            Text(words).font(Look.title(.title)).accessibilityAddTraits(.isHeader)
            content
        }
    }
}

/// A short title with a line or two under it. Rows like this share one sheet.
struct SettingsText: View {
    let title: String
    let text: String

    var body: some View {
        VStack(alignment: .leading, spacing: 6) {
            Text(title).font(Look.title(.headline))
            Text(text)
        }
        .multilineTextAlignment(.leading)
        .frame(maxWidth: .infinity, alignment: .leading)
        .padding(.horizontal, 4)
        .padding(.vertical, 16)
        .accessibilityElement(children: .combine)
    }
}

/// One of several choices. The one in use has a check mark.
struct ChoiceRow<Label: View>: View {
    let isChosen: Bool
    let choose: () -> Void
    @ViewBuilder let label: Label

    var body: some View {
        Button(action: choose) {
            HStack(spacing: 14) {
                label
                Spacer(minLength: 8)
                Image(systemName: "checkmark")
                    .fontWeight(.bold)
                    .foregroundStyle(Look.accent)
                    .opacity(isChosen ? 1 : 0)
                    .accessibilityHidden(true)
            }
            .multilineTextAlignment(.leading)
            .padding(.horizontal, 20)
            .padding(.vertical, 10)
            .frame(minHeight: 56)
            .contentShape(Rectangle())
        }
        .buttonStyle(PressStyle())
        .accessibilityElement(children: .combine)
        .accessibilityAddTraits(isChosen ? .isSelected : [])
    }
}
