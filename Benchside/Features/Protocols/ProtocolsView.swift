import SwiftUI

/// The library: saved protocols, with search and favorites.
struct ProtocolsView: View {
    @Environment(ItemKeeper<SavedProtocol>.self) private var library
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    /// The protocols opened on top of the list. Adding an ID here opens its page.
    @State private var path: [UUID] = []
    @State private var search = ""
    @State private var isAdding = false
    @State private var newName = ""
    private let text = ProtocolText()

    var body: some View {
        NavigationStack(path: $path) {
            Group {
                if library.items.isEmpty { empty } else { list }
            }
            .background { PageBackground() }
            .foregroundStyle(Look.ink)
            .navigationTitle(Copy.text("tab.protocols"))
            .navigationDestination(for: UUID.self) { ProtocolPage(id: $0, path: $path) }
            .toolbar {
                if !library.items.isEmpty {
                    ToolbarItem(placement: .primaryAction) {
                        Button { isAdding = true } label: { Label(Copy.text("protocol.add"), systemImage: "plus") }
                    }
                }
            }
        }
        .alert(Copy.text("protocol.name.title"), isPresented: $isAdding) {
            TextField(Copy.text("protocol.name"), text: $newName)
            Button(Copy.text("protocol.cancel"), role: .cancel) {}
            Button(Copy.text("protocol.create")) {
                // Only a blank name can be refused, and then nothing is added.
                if let id = try? library.add(ProtocolContent(name: newName.trimmed)) { path = [id] }
                newName = ""
            }
        }
    }

    private var empty: some View {
        ScrollView {
            VStack(spacing: 18) {
                notice
                Labware(kind: .clipboard, mood: .happy).frame(height: 180)
                Text(Copy.text("protocol.empty.title")).font(Look.title()).accessibilityAddTraits(.isHeader)
                Text(Copy.text("protocol.empty.body")).font(.title3).foregroundStyle(Look.faintInk)
                Button { isAdding = true } label: { Label(Copy.text("protocol.add"), systemImage: "plus") }
                    .buttonStyle(InkButtonStyle(isProminent: true))
            }
            .multilineTextAlignment(.center)
            .frame(maxWidth: .infinity)
            .padding(28)
        }
        .scrollBounceBehavior(.basedOnSize)
    }

    @ViewBuilder private var notice: some View {
        if let notice = library.notice { Text(text.notice(notice)).font(.callout).sketchCard() }
    }

    // MARK: List

    private var list: some View {
        let found = library.items.filter { $0.matches(search) }.byName
        return List {
            Group {
                notice
                section("protocol.favorites", found.filter(\.isFavorite))
                section(found.contains(where: \.isFavorite) ? "protocol.others" : nil, found.filter { !$0.isFavorite })
                if found.isEmpty { nothingFound }
            }
            .listRowBackground(Color.clear)
            .listRowSeparator(.hidden)
            .listRowInsets(EdgeInsets(top: 6, leading: 20, bottom: 6, trailing: 20))
        }
        .listStyle(.plain)
        .scrollContentBackground(.hidden)
        .searchable(text: $search, prompt: Copy.text("protocol.search"))
        .animation(reduceMotion ? nil : .default, value: library.items)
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
        .sensoryFeedback(.selection, trigger: item.isFavorite)
    }
}
