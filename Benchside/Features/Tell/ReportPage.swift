import SwiftUI

/// A few words about what went wrong, and all of what would be shared. The person shares it, or not.
struct ReportPage: View {
    @AppStorage(Report.draftKey) private var draft = ""
    @State private var offer: UndoOffer?
    @FocusState private var isFocused: Bool

    var body: some View {
        let report = Report.now(draft)
        SettingsScroll(title: "tell.report") {
            VStack(alignment: .leading, spacing: 14) {
                Text(Copy.text("tell.report.ask")).font(Look.title(.title3))
                TextField("", text: $draft, axis: .vertical)
                    .lineLimit(4...)
                    .focused($isFocused)
                    .inkField(isFocused: isFocused)
                    .accessibilityLabel(Copy.text("tell.report.ask"))
            }
            if !report.isEmpty {
                VStack(alignment: .leading, spacing: 14) {
                    Text(Copy.text("tell.report.all")).font(Look.title(.title3)).accessibilityAddTraits(.isHeader)
                    Text(report.text).textSelection(.enabled).sketchCard()
                    Text(Copy.text("tell.report.privacy")).font(.subheadline).foregroundStyle(Look.faintInk)
                    ShareLink(item: report.text) {
                        Label(Copy.text("tell.report.share"), systemImage: "square.and.arrow.up").frame(maxWidth: .infinity)
                    }
                    .buttonStyle(InkButtonStyle(isProminent: true))
                    Button(action: clear) { Text(Copy.text("tell.report.clear")).frame(maxWidth: .infinity) }
                        .buttonStyle(InkButtonStyle())
                }
            }
        }
        .scrollDismissesKeyboard(.interactively)
        .offersUndo($offer)
        .toolbar {
            ToolbarItemGroup(placement: .keyboard) {
                Spacer()
                Button(Copy.text("calc.done")) { isFocused = false }.fontWeight(.bold)
            }
        }
    }

    private func clear() {
        let old = draft
        draft = ""
        isFocused = false
        offer = UndoOffer(words: Copy.text("tell.report.cleared")) { draft = old }
    }
}

extension Report {
    @MainActor static func now(_ words: String) -> Report {
        let phone = UIDevice.current
        return Report(
            words: words, version: AppFacts.version, build: AppFacts.build, system: "\(phone.systemName) \(phone.systemVersion)")
    }
}
