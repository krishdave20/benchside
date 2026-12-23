import SwiftUI

/// Opens the add screen, with a file if one was sent to the app.
private struct AddLink: Identifiable {
    let id = UUID()
    var arrival: ProtocolInbox.Arrival?
}

/// The library: saved protocols, with search and favorites.
struct ProtocolsView: View {
    @Environment(ItemKeeper<SavedProtocol>.self) private var library
    @Environment(ProtocolDesk.self) private var desk
    @Environment(StarterShelf.self) private var shelf
    @Environment(ProfileKeeper.self) private var keeper
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    /// The protocols opened on top of the list. Adding an ID here opens its page.
    @State private var path: [UUID] = []
    @State private var search = ""
    @State private var adding: AddLink?
    @State private var guide: GuidePlace?
    @Environment(ProtocolInbox.self) private var inbox
    @State private var following: RunLink?
    private let text = ProtocolText()

    var body: some View {
        NavigationStack(path: $path) {
            Group {
                if isEmpty { empty } else { list }
            }
            .background { PageBackground() }
            .foregroundStyle(Look.ink)
            .navigationTitle(Copy.text("tab.protocols"))
            .navigationDestination(for: UUID.self) { ProtocolPage(id: $0, path: $path) { following = RunLink(id: $0) } }
            .toolbar {
                ToolbarItem(placement: .topBarLeading) { TalkButton() }
                if !isEmpty {
                    ToolbarItem(placement: .primaryAction) {
                        Button { adding = AddLink() } label: { Label(Copy.text("protocol.add"), systemImage: "plus") }
                    }
                }
            }
        }
        .sheet(item: $adding) { link in QuickAddView(arrival: link.arrival) { path = [$0] } }
        .sheet(item: $guide) { place in
            GuideView(place) { id in
                path = [id]
                guide = nil
            }
        }
        // `initial` because a file may have opened the app, before this screen was there.
        .onChange(of: inbox.ready, initial: true) { _, ready in
            if ready != nil { adding = AddLink(arrival: inbox.take()) }
        }
        // Covers the tabs, so a glove cannot land on one. Close goes back, and keeps the place.
        .fullScreenCover(item: $following) { FollowView(id: $0.id) }
    }

    /// A run under way is still listed after its protocol is deleted.
    private var isEmpty: Bool { library.items.isEmpty && desk.underWay.isEmpty && starters.isEmpty }

    private var starters: [Starter] { shelf.offered(for: keeper.profile.fields, beside: library.items) }

    private var empty: some View {
        ScrollView {
            VStack(spacing: 18) {
                notice
                Labware(kind: .clipboard, mood: .happy).frame(height: 180)
                Text(Copy.text("protocol.empty.title")).font(Look.title()).accessibilityAddTraits(.isHeader)
                Text(Copy.text("protocol.empty.body")).font(.title3).foregroundStyle(Look.faintInk)
                Button { adding = AddLink() } label: { Label(Copy.text("protocol.add"), systemImage: "plus") }
                    .buttonStyle(InkButtonStyle(isProminent: true))
                if shelf.showsGuide { guideCard.multilineTextAlignment(.leading).padding(.top, 10) }
            }
            .multilineTextAlignment(.center)
            .frame(maxWidth: .infinity)
            .padding(28)
        }
        .scrollBounceBehavior(.basedOnSize)
    }

    private var guideCard: some View {
        GuideCard(search: search) { guide = $0 } openSaved: { path = [$0] }
    }

    @ViewBuilder private var notice: some View {
        if let notice = library.notice { Text(text.notice(notice)).font(.callout).sketchCard() }
        if desk.unreadable > 0 { Text(text.counted("protocol.notice.runs", desk.unreadable)).font(.callout).sketchCard() }
    }

    // MARK: List

    private var list: some View {
        let found = library.items.filter { $0.matches(search) }.byName
        let offered = starters.filter { $0.content.matches(search) }
        return List {
            Group {
                notice
                if search.isBlank { underWay }
                StarterRows(starters: offered) { path = [$0] }
                section("protocol.favorites", found.filter(\.isFavorite))
                section(found.contains(where: \.isFavorite) ? "protocol.others" : offered.isEmpty ? nil : "protocol.yours", found.filter { !$0.isFavorite })
                if found.isEmpty, offered.isEmpty, !search.isBlank { nothingFound }
                // Below their own, so that it never stands between a person and their protocols.
                if showsGuide { guideCard }
            }
            .listRowBackground(Color.clear)
            .listRowSeparator(.hidden)
            .listRowInsets(EdgeInsets(top: 6, leading: 20, bottom: 6, trailing: 20))
        }
        .listStyle(.plain)
        .scrollContentBackground(.hidden)
        .searchable(text: $search, prompt: Copy.text("protocol.search"))
        .animation(reduceMotion ? nil : .default, value: library.items)
        .animation(reduceMotion ? nil : .default, value: shelf.hidden)
        .animation(reduceMotion ? nil : .default, value: shelf.isGuideHidden)
    }

    /// During a search only if there is something to find in it, in any field.
    private var showsGuide: Bool {
        shelf.showsGuide && (search.isBlank || !shelf.guideFields(for: Set(LabField.allCases), matching: search).isEmpty)
    }

    @ViewBuilder private var underWay: some View {
        if !desk.underWay.isEmpty {
            Text(Copy.text("protocol.run.underWay")).font(Look.title(.title3)).accessibilityAddTraits(.isHeader)
            ForEach(desk.underWay) { item in
                Button { following = RunLink(id: item.id) } label: {
                    HStack {
                        VStack(alignment: .leading, spacing: 4) {
                            Text(item.name).font(Look.title(.headline))
                            Text(RunText().place(item.run)).font(.subheadline).foregroundStyle(Look.faintInk)
                        }
                        .multilineTextAlignment(.leading)
                        Spacer(minLength: 8)
                        Image(systemName: "play.fill").foregroundStyle(Look.accent).accessibilityHidden(true)
                    }
                    .frame(maxWidth: .infinity, minHeight: 44, alignment: .leading)
                    .contentShape(Rectangle())
                }
                .buttonStyle(.plain)
                .sketchCard()
            }
        }
    }

    @ViewBuilder private func section(_ title: String?, _ items: [SavedProtocol]) -> some View {
        if !items.isEmpty {
            if let title {
                Text(Copy.text(title)).font(Look.title(.title3)).accessibilityAddTraits(.isHeader)
            }
            ForEach(items) { item in
                ProtocolRow(item: item) { path = [$0] }
            }
        }
    }

    private var nothingFound: some View {
        VStack(alignment: .leading, spacing: 6) {
            Text(Copy.text("protocol.search.none.title")).font(Look.title(.title3))
            Text(Copy.text("protocol.search.none.body", search.trimmed)).foregroundStyle(Look.faintInk)
        }
    }
}

private struct ProtocolRow: View {
    let item: SavedProtocol
    let open: (UUID) -> Void
    @Environment(ItemKeeper<SavedProtocol>.self) private var library
    @State private var action: ProtocolActions.Request?

    var body: some View {
        HStack(spacing: 4) {
            Button { open(item.id) } label: {
                VStack(alignment: .leading, spacing: 4) {
                    Text(item.content.name).font(Look.title(.headline))
                    Text(ProtocolText().stepCount(item.content.steps.count))
                        .font(.subheadline).foregroundStyle(Look.faintInk)
                }
                .multilineTextAlignment(.leading)
                .frame(maxWidth: .infinity, minHeight: 44, alignment: .leading)
                .contentShape(Rectangle())
            }
            // Without a style of their own, every button in a list row fires at once.
            .buttonStyle(.plain)
            StarButton(item: item)
        }
        .sketchCard()
        .swipeActions(edge: .trailing, allowsFullSwipe: false) {
            Button { action = .delete } label: { Label(Copy.text("protocol.delete"), systemImage: "trash") }
                .tint(.red)
        }
        .contextMenu { ProtocolMenu(item: item, request: $action, open: open) }
        .modifier(ProtocolActions(item: item, request: $action))
    }
}

struct StarButton: View {
    let item: SavedProtocol
    @Environment(ItemKeeper<SavedProtocol>.self) private var library

    var body: some View {
        Button { library.toggleFavorite(item.id) } label: {
            Image(systemName: item.isFavorite ? "star.fill" : "star")
                .font(.title3)
                .foregroundStyle(Look.accent)
                .frame(minWidth: 44, minHeight: 44)
                .contentShape(Rectangle())
        }
        .buttonStyle(.borderless)
        .accessibilityLabel(Copy.text(item.isFavorite ? "protocol.unstar" : "protocol.star"))
        .buzzes(.selection, trigger: item.isFavorite)
    }
}
