import SwiftUI

/// The protocols that come with the app, all on one page, with the person's own fields at the top.
struct StarterBrowser: View {
    /// Gets the ID of the person's copy once one is picked.
    let picked: (UUID) -> Void
    @State private var search = ""
    @Environment(\.dismiss) private var dismiss
    @Environment(StarterShelf.self) private var shelf
    @Environment(ProfileKeeper.self) private var keeper
    @Environment(ItemKeeper<SavedProtocol>.self) private var library

    var body: some View {
        NavigationStack {
            List {
                Group {
                    if search.isBlank { Text(Copy.text("protocol.starters.body")).foregroundStyle(Look.faintInk) }
                    ForEach(shelf.fields(first: keeper.profile.fields), id: \.self) { field in
                        let found = shelf.starters(in: field).filter { $0.content.matches(search) }
                        if !found.isEmpty {
                            Text(AccountText().field(field)).font(Look.title(.title3)).padding(.top, 14)
                                .accessibilityAddTraits(.isHeader)
                            ForEach(found, content: row)
                        }
                    }
                }
                .listRowBackground(Color.clear)
                .listRowSeparator(.hidden)
                .listRowInsets(EdgeInsets(top: 6, leading: 20, bottom: 6, trailing: 20))
            }
            .listStyle(.plain)
            .scrollContentBackground(.hidden)
            .background { PageBackground() }
            .foregroundStyle(Look.ink)
            .navigationTitle(Copy.text("protocol.starters"))
            .navigationBarTitleDisplayMode(.inline)
            .searchable(text: $search, prompt: Copy.text("protocol.search"))
            .toolbar {
                ToolbarItem(placement: .cancellationAction) { Button(Copy.text("protocol.cancel")) { dismiss() } }
            }
        }
        .tint(Look.accent)
    }

    private func row(_ starter: Starter) -> some View {
        Button {
            guard let copy = try? library.open(starter) else { return }
            picked(copy)
            dismiss()
        } label: {
            VStack(alignment: .leading, spacing: 4) {
                Text(starter.content.name).font(Look.title(.headline))
                Text(ProtocolText().stepCount(starter.content.steps.count))
                    .font(.subheadline).foregroundStyle(Look.faintInk)
            }
            .multilineTextAlignment(.leading)
            .frame(maxWidth: .infinity, minHeight: 44, alignment: .leading)
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .accessibilityHint(Copy.text("protocol.starters.open.hint"))
        .sketchCard()
    }
}
