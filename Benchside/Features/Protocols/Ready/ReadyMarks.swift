import SwiftUI

/// What to get ready for a step, as small marks. A tap changes one, and the cross takes it out.
struct ReadyMarks: View {
    /// For the numbers in the marks. Its own list of things to get ready is not used.
    let step: ProtocolStep
    let marks: [Preparation]
    /// Gets the whole new list. From then on it is the person's own.
    let set: ([Preparation]) -> Void
    @State private var isAdding = false
    @State private var changing: Preparation?
    private let text = ReadyText()

    var body: some View {
        VStack(alignment: .leading, spacing: 8) {
            ForEach(Array(marks.enumerated()), id: \.offset) { index, mark in chip(mark, index) }
            Button { isAdding = true } label: {
                Label(Copy.text("protocol.ready.add"), systemImage: "plus").font(.subheadline.weight(.semibold))
                    .frame(minHeight: 44).contentShape(Rectangle())
            }
            .buttonStyle(.plain)
            .foregroundStyle(Look.accent)
        }
        .sheet(isPresented: $isAdding) { ReadySheet(preparation: nil) { set(marks + [$0]) } }
        .sheet(item: $changing) { old in
            ReadySheet(preparation: old) { new in set(marks.map { $0 == old ? new : $0 }) }
        }
    }

    private func chip(_ mark: Preparation, _ index: Int) -> some View {
        let fact = text.mark(mark, step)
        return HStack(spacing: 4) {
            Button { changing = mark } label: {
                FactRow(facts: [fact]).frame(minWidth: 44, minHeight: 44).contentShape(Rectangle())
            }
            .accessibilityLabel(Copy.text("protocol.ready.label", fact.spoken))
            .accessibilityHint(Copy.text("protocol.ready.change.hint"))
            Button { set(marks.enumerated().filter { $0.offset != index }.map(\.element)) } label: {
                Image(systemName: "xmark").font(.footnote.bold()).foregroundStyle(Look.faintInk)
                    .frame(width: 44, height: 44).contentShape(Rectangle())
            }
            .accessibilityLabel(Copy.text("protocol.ready.remove", fact.spoken))
        }
        .buttonStyle(.plain)
        .padding(.leading, 12)
        .overlay { SketchBox(corner: 14).stroke(Look.faintInk, lineWidth: 1) }
    }
}

/// What kind of thing it is, the person's own words for it, and how early to say so.
private struct ReadySheet: View {
    let preparation: Preparation?
    let done: (Preparation) -> Void
    @State private var kind: Preparation.Kind
    @State private var words: String
    @State private var isMissing = false
    @FocusState private var isTyping: Bool
    @Environment(\.dismiss) private var dismiss

    init(preparation: Preparation?, done: @escaping (Preparation) -> Void) {
        self.preparation = preparation
        self.done = done
        _kind = State(initialValue: preparation?.kind ?? .other)
        _words = State(initialValue: preparation?.own ?? "")
    }

    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(alignment: .leading, spacing: 18) {
                    if let quote = preparation?.quote { Text(Copy.text("protocol.ready.quote", quote)).foregroundStyle(Look.faintInk) }
                    Menu {
                        ForEach(Preparation.Kind.allCases, id: \.self) { kind in
                            Button { self.kind = kind } label: { Label(ReadyText().name(kind), systemImage: ReadyText().symbol(kind)) }
                        }
                    } label: { MenuLabel(text: ReadyText().name(kind)) }
                        .accessibilityLabel(Copy.text("protocol.ready.kind"))
                        .accessibilityValue(ReadyText().name(kind))
                    VStack(alignment: .leading, spacing: 6) {
                        Text(Copy.text("protocol.ready.words")).font(.headline).accessibilityHidden(true)
                        TextField("", text: $words, axis: .vertical)
                            .lineLimit(1...4).padding(.vertical, 12).focused($isTyping).inkField(isFocused: isTyping)
                            .accessibilityLabel(Copy.text("protocol.ready.words"))
                    }
                    if isMissing { ProblemLabel(text: Copy.text("protocol.ready.missing")) }
                    ReadyLeadRow(kind: kind).id(kind)
                    Text(Copy.text("protocol.ready.lead.hint")).font(.footnote).foregroundStyle(Look.faintInk)
                    Button(action: finish) { Text(Copy.text("protocol.done")).frame(maxWidth: .infinity) }
                        .buttonStyle(InkButtonStyle(isProminent: true))
                }
                .padding(20)
            }
            .background { PageBackground() }
            .foregroundStyle(Look.ink)
            .navigationTitle(Copy.text("protocol.ready.title"))
            .navigationBarTitleDisplayMode(.inline)
            .toolbar { ToolbarItem(placement: .cancellationAction) { Button(Copy.text("protocol.cancel")) { dismiss() } } }
        }
        .tint(Look.accent)
        .onChange(of: words) { isMissing = false }
        .onChange(of: kind) { isMissing = false }
        .sensoryFeedback(.warning, trigger: isMissing) { _, new in new }
    }

    private func finish() {
        // "Something else" says nothing without words.
        if kind == .other, words.isBlank {
            isMissing = true
            AccessibilityNotification.Announcement(Copy.text("protocol.ready.missing")).post()
            return
        }
        var new = preparation ?? Preparation(kind: kind)
        // What was found belongs to the kind it was found as.
        if new.kind != kind { new = Preparation(kind: kind) }
        new.own = words.nilIfBlank
        done(new)
        dismiss()
    }
}

/// How early to say so, for one kind.
struct ReadyLeadRow: View {
    let kind: Preparation.Kind
    @AppStorage private var minutes: Int

    init(kind: Preparation.Kind) {
        self.kind = kind
        _minutes = AppStorage(wrappedValue: ReadyLeads.usual, ReadyLeads.key(kind))
    }

    var body: some View {
        Stepper(value: $minutes, in: ReadyLeads.range, step: ReadyLeads.step) {
            VStack(alignment: .leading, spacing: 2) {
                Label(ReadyText().name(kind), systemImage: ReadyText().symbol(kind)).font(.headline)
                Text(Copy.text("protocol.ready.lead", String(minutes))).font(Look.number(.subheadline)).monospacedDigit()
            }
        }
        .frame(minHeight: 44)
    }
}

/// All of them, ready to put on a settings page.
struct ReadyLeadRows: View {
    var body: some View {
        VStack(alignment: .leading, spacing: 14) {
            Text(Copy.text("protocol.ready.lead.hint")).font(.subheadline).foregroundStyle(Look.faintInk)
            ForEach(Preparation.Kind.allCases, id: \.self) { ReadyLeadRow(kind: $0) }
        }
    }
}
