import SwiftUI

/// Where in the guide to open it.
struct GuidePlace: Identifiable {
    let id = UUID()
    var entry: GuideEntry?
    var search = ""
}

/// Species names in the guide, set in italics as they are in print.
enum GuideText {
    private static let species = ["Escherichia coli", "E. coli", "Arabidopsis", "Agrobacterium"]

    static func styled(_ words: String) -> AttributedString {
        var styled = AttributedString(words)
        for name in species {
            var start = styled.startIndex
            while let range = styled[start...].range(of: name) {
                styled[range].inlinePresentationIntent = .emphasized
                start = range.upperBound
            }
        }
        return styled
    }
}

/// One field's rows under a heading that folds them away.
struct GuideFieldRows: View {
    let field: LabField
    let entries: [GuideEntry]
    /// While searching there is no point in hiding what was found.
    let isAlwaysOpen: Bool
    let open: (GuideEntry) -> Void
    @State private var isOpen = false
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    private var showsRows: Bool { isOpen || isAlwaysOpen }

    var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            Button {
                withAnimation(reduceMotion ? nil : .snappy) { isOpen.toggle() }
            } label: {
                HStack(spacing: 10) {
                    Text(AccountText().field(field)).font(.headline).multilineTextAlignment(.leading)
                    Spacer(minLength: 8)
                    Text(String(entries.count)).font(Look.number(.subheadline)).foregroundStyle(Look.faintInk)
                    if !isAlwaysOpen {
                        Image(systemName: "chevron.down").foregroundStyle(Look.accent)
                            .rotationEffect(.degrees(isOpen ? 180 : 0))
                    }
                }
                .frame(maxWidth: .infinity, minHeight: 44)
                .contentShape(Rectangle())
            }
            // Without a style of their own, every button in a list row fires at once.
            .buttonStyle(.plain)
            .disabled(isAlwaysOpen)
            .accessibilityElement(children: .ignore)
            .accessibilityLabel(AccountText().field(field))
            .accessibilityValue(ProtocolText().counted("guide.count", entries.count))
            .accessibilityHint(isAlwaysOpen ? "" : Copy.text(isOpen ? "guide.field.close" : "guide.field.open"))
            .accessibilityAddTraits(.isButton)
            if showsRows {
                ForEach(entries) { entry in
                    Divider()
                    GuideRow(entry: entry, field: field) { open(entry) }
                }
            }
        }
    }
}

/// A row with what it is for, or with the person's own version once there is one.
private struct GuideRow: View {
    let entry: GuideEntry
    let field: LabField
    let open: () -> Void
    @Environment(ItemKeeper<SavedProtocol>.self) private var library

    var body: some View {
        let version = library.version(of: entry)
        Button(action: open) {
            HStack(spacing: 8) {
                VStack(alignment: .leading, spacing: 2) {
                    Text(GuideText.styled(entry.name)).font(.body.weight(.medium))
                    Text(version.map { AttributedString(Copy.text("guide.yours", $0.content.name)) } ?? GuideText.styled(entry.purpose(in: field)))
                        .font(.subheadline).foregroundStyle(Look.faintInk)
                }
                .multilineTextAlignment(.leading)
                Spacer(minLength: 8)
                Image(systemName: version == nil ? "chevron.right" : "checkmark.circle.fill")
                    .font(.subheadline).foregroundStyle(version == nil ? Look.faintInk : Look.accent)
                    .accessibilityHidden(true)
            }
            .padding(.vertical, 6)
            .frame(maxWidth: .infinity, minHeight: 44, alignment: .leading)
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .accessibilityHint(Copy.text(version == nil ? "guide.row.hint" : "guide.row.hint.yours"))
    }
}

/// The guide on the Protocols page: one card, with the person's fields folded up.
struct GuideCard: View {
    var search = ""
    /// A row without a version, or the whole list.
    let show: (GuidePlace) -> Void
    let openSaved: (UUID) -> Void
    @Environment(StarterShelf.self) private var shelf
    @Environment(ProfileKeeper.self) private var keeper
    @Environment(ItemKeeper<SavedProtocol>.self) private var library

    var body: some View {
        let mine = shelf.guideFields(for: keeper.profile.fields, matching: search)
        VStack(alignment: .leading, spacing: 4) {
            HStack {
                Text(Copy.text("guide.title")).font(Look.title(.title3)).accessibilityAddTraits(.isHeader)
                Spacer()
                Menu {
                    Button(Copy.text("guide.hide"), systemImage: "eye.slash") { shelf.setGuideHidden(true) }
                } label: {
                    Image(systemName: "ellipsis").font(.headline).foregroundStyle(Look.accent)
                        .frame(width: 44, height: 44)
                        .contentShape(Rectangle())
                }
                .accessibilityLabel(Copy.text("guide.options"))
            }
            ForEach(mine, id: \.self) { field in
                GuideFieldRows(field: field, entries: shelf.guide.entries(in: field, matching: search), isAlwaysOpen: !search.isBlank) {
                    if let version = library.version(of: $0) { openSaved(version.id) } else { show(GuidePlace(entry: $0)) }
                }
                Divider()
            }
            Button { show(GuidePlace(search: search)) } label: {
                Text(Copy.text("guide.all")).underline().frame(maxWidth: .infinity, minHeight: 44, alignment: .leading)
                    .contentShape(Rectangle())
            }
            .buttonStyle(.plain)
        }
        .sketchCard()
    }
}
