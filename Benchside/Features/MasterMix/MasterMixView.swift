import SwiftUI

/// Every master mix, the one used last at the top. One that was left half ticked opens by itself,
/// because that is what somebody came back for.
struct MasterMixView: View {
    private struct Opened: Hashable { let id: UUID }

    @Environment(ItemKeeper<MixSheet>.self) private var keeper
    @Environment(ItemKeeper<PlateSheet>.self) private var plates
    @State private var hasLooked = false
    @State private var resumed: UUID?
    @State private var opened: Opened?
    @State private var offer: UndoOffer?
    @State private var line = Int.random(in: 1...2)

    var body: some View {
        Group {
            if let resumed, keeper[resumed] != nil {
                MixPage(id: resumed) { self.resumed = nil }
            } else {
                list
            }
        }
        .onAppear {
            // Only on the way in. Afterwards the page stays where the person put it.
            guard !hasLooked else { return }
            hasLooked = true
            if case .mix(let mix, _) = HalfDone.latest(plates: [], mixes: keeper.items) { resumed = mix.id }
        }
    }

    private var list: some View {
        // An empty one is only a page that nobody wrote on yet.
        let mixes = keeper.items.latestFirst.filter { !$0.isBlank }
        return List {
            VStack(alignment: .leading, spacing: 16) {
                if keeper.notice != nil { MixNotice() }
                if mixes.isEmpty {
                    VStack(spacing: 14) {
                        Labware(kind: .tube, mood: .happy).frame(height: 104)
                        Text(Copy.text("mix.empty.\(line)")).font(Look.title(.title3)).multilineTextAlignment(.center)
                    }
                    .frame(maxWidth: .infinity)
                }
                Button(action: start) { Label(Copy.text("mix.new"), systemImage: "plus").frame(maxWidth: .infinity) }
                    .buttonStyle(InkButtonStyle(isProminent: mixes.isEmpty))
            }
            .onPage()
            ForEach(Array(mixes.enumerated()), id: \.element.id) { index, mix in
                row(mix).onSheet(row: index, of: mixes.count, hasIcon: false)
            }
        }
        .inkList()
        .navigationTitle(Copy.text("mix.title"))
        .navigationBarTitleDisplayMode(.inline)
        .navigationDestination(item: $opened) { MixPage(id: $0.id) }
        .offersUndo($offer)
    }

    private func start() {
        let new = keeper.items.first(where: \.isBlank) ?? MixSheet()
        keeper.put(new)
        opened = Opened(id: new.id)
    }

    private func delete(_ mix: MixSheet) {
        keeper.remove(mix.id)
        offer = UndoOffer(words: Copy.text("plate.deleted", mix.title)) { [keeper] in keeper.put(mix) }
    }

    private func row(_ mix: MixSheet) -> some View {
        HStack(spacing: 8) {
            Button { opened = Opened(id: mix.id) } label: {
                VStack(alignment: .leading, spacing: 3) {
                    Text(mix.title).font(.headline)
                    Text(details(mix)).font(.subheadline).monospacedDigit().foregroundStyle(Look.faintInk)
                }
                .multilineTextAlignment(.leading)
                .frame(maxWidth: .infinity, minHeight: 52, alignment: .leading)
                .contentShape(Rectangle())
            }
            .buttonStyle(.borderless)
            Menu {
                Button(role: .destructive) { delete(mix) } label: { deleteLabel }
            } label: {
                Image(systemName: "ellipsis").foregroundStyle(Look.faintInk).frame(minWidth: 44, minHeight: 44).contentShape(Rectangle())
            }
            .buttonStyle(.borderless)
            .accessibilityLabel(Copy.text("plate.more", mix.title))
        }
        .swipeActions { Button(role: .destructive) { delete(mix) } label: { deleteLabel } }
    }

    private var deleteLabel: some View { Label(Copy.text("plate.delete"), systemImage: "trash") }

    /// "2 of 4 in", or how many reagents it has, and the plate if the title does not say it.
    private func details(_ mix: MixSheet) -> String {
        let count: String
        if mix.isMixing, case .done(let plan) = mix.outcome() {
            count = plan.progress(of: mix)
        } else {
            count = SessionText().count("mix.reagents", mix.reagents.count { !$0.isBlank })
        }
        let plate = mix.plate.flatMap { plates[$0] }.map { PlateText().title($0.map) }.flatMap { $0 == mix.title ? nil : $0 }
        return [count, plate.map { Copy.text("mix.for", $0) }].compactMap(\.self).joined(separator: ". ")
    }
}

struct MixNotice: View {
    var body: some View {
        Label(Copy.text("mix.notSaved"), systemImage: "exclamationmark.triangle.fill")
            .symbolRenderingMode(.multicolor)
            .font(.callout)
    }
}
