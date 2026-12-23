import SwiftUI

/// The pasted list as the app read it, one card for each thing. Questions that go for the whole list
/// come first. Nothing is saved while a row still needs something and is not skipped.
struct PasteCheckView: View {
    let job: PasteJob
    @State var sheet: PasteSheet
    let done: (UndoOffer?) -> Void
    @State private var problem: String?

    var body: some View {
        let shelf = job.shelf()
        let plan = PastePlan(sheet, shelf: shelf)
        let text = PasteText(kind: job.kind, places: LocationList(shelf.places.all + plan.newPlaces + plan.pastedPlaces))
        ScrollViewReader { page in
            ScrollView {
                LazyVStack(alignment: .leading, spacing: 14) {
                    Text(text.summary(plan)).font(Look.title(.title3)).monospacedDigit()
                    if let cut = sheet.table.cut { ProblemLabel(text: text.cut(cut)) }
                    PasteQuestions(sheet: $sheet, plan: plan, text: text)
                    if !plan.waiting.isEmpty {
                        Button { for item in plan.waiting { sheet.skip(item.id, true) } } label: {
                            Text(Copy.text("paste.waiting.skip")).frame(maxWidth: .infinity)
                        }
                        .buttonStyle(InkButtonStyle())
                    }
                    if sheet.table.isTable { PasteColumns(sheet: $sheet, text: text) }
                    ForEach(plan.items) { item in PasteCard(sheet: $sheet, item: item, text: text).id(item.id) }
                    leftOut(text)
                }
                .padding(20)
            }
            .scrollDismissesKeyboard(.interactively)
            .safeAreaInset(edge: .bottom) { saveBar(plan, page) }
        }
        .background { PageBackground() }
        .foregroundStyle(Look.ink)
        .navigationTitle(Copy.text("paste.check"))
        .navigationBarTitleDisplayMode(.inline)
        .onChange(of: sheet) { problem = nil }
        .buzzes(.warning, trigger: problem) { _, new in new != nil }
    }

    /// Text that is in no row, and whole columns nobody wanted.
    @ViewBuilder private func leftOut(_ text: PasteText) -> some View {
        let columns = sheet.leftOutColumns.map { $0.title ?? $0.example ?? "" }.filter { !$0.isEmpty }
        let lines = sheet.table.leftOut + columns.map { Copy.text("paste.leftOut.column", $0) }
        if !lines.isEmpty {
            VStack(alignment: .leading, spacing: 8) {
                Text(Copy.text("paste.leftOut")).font(.headline).accessibilityAddTraits(.isHeader)
                ForEach(Array(lines.enumerated()), id: \.offset) { Text($0.element).font(.subheadline).foregroundStyle(Look.faintInk) }
            }
            .sketchCard()
        }
    }

    private func saveBar(_ plan: PastePlan, _ page: ScrollViewProxy) -> some View {
        VStack(spacing: 10) {
            if let problem { ProblemLabel(text: problem) }
            Button { save(plan, page) } label: {
                Text(Copy.text("paste.save", String(plan.ready.count))).monospacedDigit().frame(maxWidth: .infinity)
            }
            .buttonStyle(InkButtonStyle(isProminent: true))
        }
        .padding(.horizontal, 20)
        .padding(.vertical, 12)
        .footOfPage()
    }

    private func save(_ plan: PastePlan, _ page: ScrollViewProxy) {
        if let first = plan.waiting.first {
            page.scrollTo(first.id, anchor: .top)
            show("paste.save.waiting")
        } else if plan.ready.isEmpty {
            show("paste.save.none")
        } else {
            let undo = job.save(plan)
            done(undo.map { UndoOffer(words: Copy.text("paste.added", String(plan.ready.count)), undo: $0) })
        }
    }

    private func show(_ key: String) {
        problem = Copy.text(key)
        AccessibilityNotification.Announcement(Copy.text(key)).post()
    }
}

extension PastePlan {
    /// The locations that are rows themselves, so that others can say they are inside them.
    var pastedPlaces: [Location] {
        ready.compactMap { if case .location(let place)? = $0.thing { place } else { nil } }
    }
}
