import SwiftUI

/// Entries that answer a question, each with its date. The words are the record's own.
struct AskNotebook: View {
    let question: NotebookQuestion
    @Environment(SessionLog.self) private var log

    var body: some View {
        let answer = question.answer(sessions: log.all, notes: log.notes)
        SheetTitle("ask.title", isFirst: true)
        Text(about(answer)).foregroundStyle(Look.faintInk).onPage()
        ForEach(Array(answer.hits.enumerated()), id: \.element.id) { index, hit in
            AskedRow(hit: hit).onSheet(row: index, of: answer.hits.count)
        }
        if answer.total > answer.hits.count {
            Text(Copy.text("ask.more", String(answer.hits.count), String(answer.total))).foregroundStyle(Look.faintInk).onPage()
        }
    }

    private func about(_ answer: NotebookQuestion.Answer) -> String {
        Copy.text(answer.hits.isEmpty ? "ask.none" : answer.hasEveryWord ? "ask.found" : "ask.some")
    }
}

/// The value that was asked about, then the entry it is from and when that was. It opens the session.
private struct AskedRow: View {
    let hit: NotebookQuestion.Hit
    private let text = SessionText()
    private let quantities = QuantityText()

    var body: some View {
        if let session = hit.session {
            NavigationLink(value: NotebookPage.session(session.id)) { label }
        } else {
            label
        }
    }

    private var label: some View {
        let content = hit.entry.content
        return VStack(alignment: .leading, spacing: 4) {
            ForEach(Array(shown.enumerated()), id: \.offset) { _, value in
                Text(quantities.screen(value.value, field: .volume)).font(Look.number(.title2))
                    + Text("  \(value.label)\(value.isEstimate ? " (\(Copy.text("week.methods.estimate")))" : "")").font(.subheadline)
            }
            Text(text.title(content)).font(.body.weight(hit.entry.isNote ? .regular : .semibold))
            if let detail = text.detail(content) { Text(detail) }
            Text([hit.session?.title, when].compactMap(\.self).joined(separator: ", ")).font(.footnote).foregroundStyle(Look.faintInk)
        }
        .monospacedDigit()
        // A list sometimes gives a row too little height, which would cut a label short.
        .fixedSize(horizontal: false, vertical: true)
        .frame(maxWidth: .infinity, alignment: .leading)
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(spoken)
    }

    /// A long program has a value for each part. Three is enough to know if it is the right entry.
    private var shown: [LoggedValue] { Array(hit.values.prefix(3)) }
    /// Always with the year, because last time can be long ago.
    private var when: String { hit.entry.at.formatted(.dateTime.weekday().day().month().year().hour().minute()) }

    private var spoken: String {
        (shown.map { "\($0.label), \(quantities.spoken($0.value, field: .volume))" }
            + [text.title(hit.entry.content), text.detail(hit.entry.content, spoken: true), hit.session?.title, when].compactMap(\.self))
            .joined(separator: ". ")
    }
}
