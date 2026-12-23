import SwiftUI

/// The master mix: what one reaction takes, then a list to tick while it goes into the tube.
struct MasterMixView: View {
    @Environment(ItemKeeper<MixSheet>.self) private var keeper
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @State private var offer: UndoOffer?
    @State private var isTyping = false

    /// The one mix there is. Every change is saved at once.
    private var sheet: Binding<MixSheet> {
        Binding(
            get: { keeper.items.first ?? .blank },
            set: { if $0 != keeper.items.first ?? .blank { keeper.put($0) } })
    }

    var body: some View {
        let mix = sheet.wrappedValue
        let outcome = mix.outcome()
        ScrollView {
            VStack(alignment: .leading, spacing: 20) {
                if keeper.notice != nil {
                    Label(Copy.text("mix.notSaved"), systemImage: "exclamationmark.triangle.fill")
                        .symbolRenderingMode(.multicolor)
                        .font(.callout)
                }
                if mix.isMixing, case .done(let plan) = outcome {
                    MixChecklist(sheet: sheet, plan: plan)
                } else {
                    MixForm(sheet: sheet, outcome: outcome, offer: $offer, isTyping: $isTyping)
                }
            }
            .padding(20)
        }
        .scrollDismissesKeyboard(.interactively)
        // Counts only while the list to tick is up. `FillState` checks that.
        .filledByVoice(.mix(mix.id))
        .safeAreaInset(edge: .bottom, spacing: 0) {
            if mix.isMixing, case .done(let plan) = outcome { MixNext(sheet: sheet, plan: plan) }
        }
        .background { PageBackground() }
        .foregroundStyle(Look.ink)
        .animation(reduceMotion ? nil : .snappy, value: mix.isMixing)
        .navigationTitle(Copy.text("mix.title"))
        .navigationBarTitleDisplayMode(.inline)
        .toolbar {
            ToolbarItemGroup(placement: .topBarTrailing) {
                if mix.isMixing { TalkButton() }
                if !mix.isBlank { more(mix) }
            }
        }
        .offersUndo($offer)
        .recordsAnswer(answer(mix, outcome), isTyping: isTyping, kept: sheet.kept)
    }

    /// Finished once the list is up. Until then somebody is still writing it down.
    private func answer(_ mix: MixSheet, _ outcome: MixSheet.Outcome) -> LoggedCalculation? {
        guard mix.isMixing, case .done(let plan) = outcome else { return nil }
        return LoggedCalculation(plan.record)
    }

    private func more(_ mix: MixSheet) -> some View {
        Menu {
            if !mix.added.isEmpty {
                Button(Copy.text("mix.again"), systemImage: "arrow.counterclockwise") {
                    change(saying: "mix.again.done") { $0.startAgain() }
                }
            }
            Button(Copy.text("mix.clear"), systemImage: "trash", role: .destructive) {
                change(saying: "mix.clear.done") { $0 = MixSheet(id: $0.id) }
            }
        } label: {
            Image(systemName: "ellipsis.circle").frame(minWidth: 44, minHeight: 44)
        }
        .accessibilityLabel(Copy.text("mix.more"))
    }

    private func change(saying key: String, _ body: (inout MixSheet) -> Void) {
        let before = sheet.wrappedValue
        body(&sheet.wrappedValue)
        offer = UndoOffer(words: Copy.text(key)) { [keeper] in keeper.put(before) }
    }
}
