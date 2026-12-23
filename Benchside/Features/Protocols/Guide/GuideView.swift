import SwiftUI

/// The whole guide, all fields, with the person's own first.
struct GuideView: View {
    let openSaved: (UUID) -> Void
    @State private var path: [GuideEntry]
    @State private var search: String
    @Environment(StarterShelf.self) private var shelf
    @Environment(ProfileKeeper.self) private var keeper
    @Environment(ItemKeeper<SavedProtocol>.self) private var library
    @Environment(\.dismiss) private var dismiss

    init(_ place: GuidePlace = GuidePlace(), openSaved: @escaping (UUID) -> Void) {
        self.openSaved = openSaved
        _path = State(initialValue: place.entry.map { [$0] } ?? [])
        _search = State(initialValue: place.search)
    }

    var body: some View {
        let mine = keeper.profile.fields
        let order = LabField.allCases.filter(mine.contains) + LabField.allCases.filter { !mine.contains($0) }
        let found = shelf.guideFields(for: Set(order), matching: search)
        NavigationStack(path: $path) {
            ScrollView {
                VStack(alignment: .leading, spacing: 14) {
                    Text(Copy.text("guide.hint")).foregroundStyle(Look.faintInk)
                    ForEach(order.filter(found.contains), id: \.self) { field in
                        GuideFieldRows(
                            field: field, entries: shelf.guide.entries(in: field, matching: search), isAlwaysOpen: !search.isBlank
                        ) { open($0) }
                        .sketchCard()
                    }
                    if found.isEmpty {
                        Text(Copy.text("guide.search.none", search.trimmed)).font(.headline)
                    }
                }
                .frame(maxWidth: .infinity, alignment: .leading)
                .padding(20)
            }
            .background { PageBackground() }
            .foregroundStyle(Look.ink)
            .navigationTitle(Copy.text("guide.title"))
            .navigationBarTitleDisplayMode(.inline)
            .searchable(text: $search, prompt: Copy.text("guide.search"))
            .navigationDestination(for: GuideEntry.self) { GuidePage(entry: $0, openSaved: openSaved) }
            .toolbar {
                ToolbarItem(placement: .cancellationAction) { Button(Copy.text("protocol.done")) { dismiss() } }
            }
        }
        .tint(Look.accent)
    }

    private func open(_ entry: GuideEntry) {
        if let version = library.version(of: entry) { openSaved(version.id) } else { path = [entry] }
    }
}

/// One row of the guide: what it is for, where it usually comes from, and the way to add the lab's own.
struct GuidePage: View {
    let entry: GuideEntry
    let openSaved: (UUID) -> Void
    @Environment(ItemKeeper<SavedProtocol>.self) private var library
    @State private var isAdding = false
    @State private var offer: UndoOffer?

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 14) {
                Text(GuideText.styled(entry.name)).font(Look.title(.largeTitle)).accessibilityAddTraits(.isHeader)
                VStack(alignment: .leading, spacing: 10) {
                    ForEach(entry.uses, id: \.field) { use in
                        VStack(alignment: .leading, spacing: 2) {
                            Text(AccountText().field(use.field)).font(.subheadline).foregroundStyle(Look.faintInk)
                            Text(GuideText.styled(use.purpose))
                        }
                        .accessibilityElement(children: .combine)
                    }
                }
                .sketchCard()
                VStack(alignment: .leading, spacing: 6) {
                    Text(Copy.text("guide.source")).font(.headline)
                    ForEach(entry.sources, id: \.self) { Text(GuideText.styled($0)).textSelection(.enabled) }
                    Text(Copy.text("guide.source.unchecked")).font(.subheadline).foregroundStyle(Look.faintInk)
                }
                .sketchCard()
                if let version = library.version(of: entry) {
                    Button { openSaved(version.id) } label: { Text(Copy.text("guide.open")).frame(maxWidth: .infinity) }
                        .buttonStyle(InkButtonStyle(isProminent: true))
                } else {
                    ForEach(library.sameName(as: entry), content: linkCard)
                    Text(Copy.text("guide.noSteps")).foregroundStyle(Look.faintInk)
                    Button { isAdding = true } label: {
                        Label(Copy.text("guide.add"), systemImage: "plus").frame(maxWidth: .infinity)
                    }
                    .buttonStyle(InkButtonStyle(isProminent: true))
                }
            }
            .frame(maxWidth: .infinity, alignment: .leading)
            .padding(20)
        }
        .background { PageBackground() }
        .foregroundStyle(Look.ink)
        .navigationBarTitleDisplayMode(.inline)
        .offersUndo($offer)
        .sheet(isPresented: $isAdding) { QuickAddView(entry: entry, saved: openSaved) }
    }

    /// The same name is a reason to ask, and not to decide.
    private func linkCard(_ item: SavedProtocol) -> some View {
        VStack(alignment: .leading, spacing: 10) {
            Text(Copy.text("guide.link.question", item.content.name)).font(.headline)
            Text(ProtocolText().stepCount(item.content.steps.count)).font(.subheadline).foregroundStyle(Look.faintInk)
            Button(Copy.text("guide.link")) {
                library.link(item.id, to: entry)
                offer = UndoOffer(words: Copy.text("guide.linked")) { library.unlink(item.id) }
            }
            .buttonStyle(InkButtonStyle())
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .sketchCard()
    }
}

/// On a protocol's own page: the source it was filed under, and the way to let go of the guide.
struct GuideLinkCard: View {
    let item: SavedProtocol
    let link: GuideLink
    @Binding var offer: UndoOffer?
    @Environment(StarterShelf.self) private var shelf
    @Environment(ItemKeeper<SavedProtocol>.self) private var library

    var body: some View {
        VStack(alignment: .leading, spacing: 10) {
            Text(link.fields.map(AccountText().field).formatted(.list(type: .and))).font(.subheadline).foregroundStyle(Look.faintInk)
            if !link.source.isBlank { Text(source).font(.subheadline) }
            Button(Copy.text("guide.unlink")) {
                guard let old = library.unlink(item.id) else { return }
                offer = UndoOffer(words: Copy.text("guide.unlinked")) { library.relink(item.id, old) }
            }
            .buttonStyle(InkButtonStyle())
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .sketchCard()
    }

    /// One that the person wrote is theirs, and not the usual one.
    private var source: String {
        let isUsual = shelf.guide[link.entry]?.sources.joined(separator: "\n") == link.source
        return Copy.text(isUsual ? "guide.source.line" : "protocol.origin.source", link.source)
    }
}
