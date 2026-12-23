import SwiftUI

/// One master mix: what one reaction takes, then a list to tick while it goes into the tube.
struct MixPage: View {
    private struct PlateLink: Hashable { let id: UUID }

    let id: UUID
    /// The plate page this was opened from. Going on to that plate is then only going back.
    var cameFrom: UUID?
    /// Goes to the list of mixes, where the way back does not lead there.
    var showAll: (() -> Void)?

    init(id: UUID, cameFrom: UUID? = nil, showAll: (() -> Void)? = nil) {
        self.id = id
        self.cameFrom = cameFrom
        self.showAll = showAll
    }

    @Environment(ItemKeeper<MixSheet>.self) private var keeper
    @Environment(ItemKeeper<PlateSheet>.self) private var plates
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @Environment(\.dismiss) private var dismiss
    @State private var offer: UndoOffer?
    @State private var isTyping = false
    @State private var filling: PlateLink?

    var body: some View {
        Group {
            if let saved = keeper[id] { page(binding(saved)) }
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .background { PageBackground() }
        .foregroundStyle(Look.ink)
        .navigationBarTitleDisplayMode(.inline)
        .navigationDestination(item: $filling) { PlatePage(id: $0.id) }
        .offersUndo($offer)
        .onAppear { if var mix = keeper[id], !mix.isBlank { mix.used = .now; keeper.put(mix) } }
        .onChange(of: keeper[id] == nil) { _, isGone in if isGone { dismiss() } }
    }

    /// Every change is saved at once. A mix that was deleted does not come back because its page closes.
    private func binding(_ saved: MixSheet) -> Binding<MixSheet> {
        Binding(
            get: { keeper[id] ?? saved },
            set: { new in
                guard let old = keeper[id], new != old else { return }
                var new = new
                new.used = .now
                keeper.put(new)
            })
    }

    private func page(_ sheet: Binding<MixSheet>) -> some View {
        let mix = sheet.wrappedValue
        let outcome = mix.outcome()
        let plate = mix.plate.flatMap { plates[$0]?.map }
        return ScrollView {
            VStack(alignment: .leading, spacing: 20) {
                if keeper.notice != nil { MixNotice() }
                if mix.isMixing, case .done(let plan) = outcome {
                    MixChecklist(sheet: sheet, plan: plan, plate: plate)
                } else {
                    MixForm(sheet: sheet, outcome: outcome, plate: plate, offer: $offer, isTyping: $isTyping)
                }
            }
            .padding(20)
        }
        .scrollDismissesKeyboard(.interactively)
        // Counts only while the list to tick is up. `FillState` checks that.
        .filledByVoice(.mix(id))
        .safeAreaInset(edge: .bottom, spacing: 0) {
            if mix.isMixing, case .done(let plan) = outcome { MixNext(sheet: sheet, plan: plan, fill: fill(plate, plan)) }
        }
        .animation(reduceMotion ? nil : .snappy, value: mix.isMixing)
        .navigationTitle(mix.title)
        .toolbar {
            ToolbarItemGroup(placement: .topBarTrailing) {
                if mix.isMixing { TalkButton() }
                if let showAll {
                    Button(action: showAll) { Image(systemName: "list.bullet").frame(minWidth: 44, minHeight: 44) }
                        .accessibilityLabel(Copy.text("mix.all"))
                }
                if !mix.isBlank { more(sheet) }
            }
        }
        .recordsAnswer(answer(mix, outcome), isTyping: isTyping, kept: sheet.kept)
    }

    /// Finished once the list is up. Until then somebody is still writing it down.
    private func answer(_ mix: MixSheet, _ outcome: MixSheet.Outcome) -> LoggedCalculation? {
        guard mix.isMixing, case .done(let plan) = outcome else { return nil }
        return mix.entry(plan)
    }

    /// The way on to the plate. Not while the plate has ticks, because those are for something else.
    private func fill(_ plate: PlateMap?, _ plan: MixSheet.Plan) -> MixNext.Fill? {
        guard let plate, plate.marks.isEmpty, let volume = plan.perWell else { return nil }
        return MixNext.Fill(name: plate.name.nilIfBlank, volume: volume) {
            guard var sheet = plates[plate.id] else { return }
            sheet.map.volume = volume
            sheet.stage = .filling
            plates.put(sheet)
            if cameFrom == plate.id { dismiss() } else { filling = PlateLink(id: plate.id) }
        }
    }

    private func more(_ sheet: Binding<MixSheet>) -> some View {
        Menu {
            if !sheet.wrappedValue.added.isEmpty {
                Button(Copy.text("mix.again"), systemImage: "arrow.counterclockwise") {
                    change(sheet, saying: "mix.again.done") { $0.startAgain() }
                }
            }
            Button(Copy.text("mix.clear"), systemImage: "trash", role: .destructive) {
                change(sheet, saying: "mix.clear.done") { $0 = MixSheet(id: $0.id) }
            }
        } label: {
            Image(systemName: "ellipsis.circle").frame(minWidth: 44, minHeight: 44)
        }
        .accessibilityLabel(Copy.text("mix.more"))
    }

    private func change(_ sheet: Binding<MixSheet>, saying key: String, _ body: (inout MixSheet) -> Void) {
        let before = sheet.wrappedValue
        body(&sheet.wrappedValue)
        offer = UndoOffer(words: Copy.text(key)) { [keeper] in keeper.put(before) }
    }
}
