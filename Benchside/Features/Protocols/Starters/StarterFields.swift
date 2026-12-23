import SwiftUI

/// The protocols that come with the app, one page for each field. Reached from "Add a protocol".
struct StarterFields: View {
    /// Gets the ID of the person's copy once one is picked.
    let picked: (UUID) -> Void
    @Environment(StarterShelf.self) private var shelf
    @Environment(ProfileKeeper.self) private var keeper

    var body: some View {
        SettingsScroll(title: "protocol.starters") {
            Text(Copy.text("protocol.starters.body")).sketchCard()
            RuledRows(items: shelf.fields(first: keeper.profile.fields).map(Row.init)) { row in
                NavigationLink { StarterList(field: row.id, picked: picked) } label: {
                    HStack {
                        Text(AccountText().field(row.id)).fontWeight(.semibold)
                        Spacer(minLength: 12)
                        Image(systemName: "chevron.forward").foregroundStyle(Look.faintInk).accessibilityHidden(true)
                    }
                    .frame(minHeight: 52)
                    .contentShape(Rectangle())
                }
            }
            .buttonStyle(PressStyle())
        }
    }

    private struct Row: Identifiable { let id: LabField }
}

private struct StarterList: View {
    let field: LabField
    let picked: (UUID) -> Void
    @State private var search = ""
    @Environment(StarterShelf.self) private var shelf
    @Environment(ItemKeeper<SavedProtocol>.self) private var library

    var body: some View {
        List {
            ForEach(shelf.starters(in: field).filter { $0.content.matches(search) }) { starter in
                Button { if let copy = try? library.open(starter) { picked(copy) } } label: {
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
            .listRowBackground(Color.clear)
            .listRowSeparator(.hidden)
            .listRowInsets(EdgeInsets(top: 6, leading: 20, bottom: 6, trailing: 20))
        }
        .listStyle(.plain)
        .scrollContentBackground(.hidden)
        .background { PageBackground() }
        .foregroundStyle(Look.ink)
        .navigationTitle(AccountText().field(field))
        .navigationBarTitleDisplayMode(.inline)
        .searchable(text: $search, prompt: Copy.text("protocol.search"))
    }
}
