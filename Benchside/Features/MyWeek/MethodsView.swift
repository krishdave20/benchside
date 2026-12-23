import SwiftUI

/// Pick a session to write up.
struct MethodsList: View {
    @Environment(MyWeek.self) private var week

    var body: some View {
        let sessions = [week.log.current].compactMap(\.self) + week.log.past
        List {
            WeekNotice()
            if sessions.isEmpty { WeekEmpty(name: "methods", labware: .plate) }
            ForEach(Array(sessions.enumerated()), id: \.element.id) { index, session in
                NavigationLink { MethodsView(id: session.id) } label: {
                    VStack(alignment: .leading, spacing: 4) {
                        Text(MyWeekText().name(session)).font(.system(.headline, design: .serif))
                        Text(SessionText().count("session.entries", session.entries.count))
                            .font(.subheadline)
                            .foregroundStyle(Look.faintInk)
                    }
                    .frame(minHeight: 44)
                }
                .onSheet(row: index, of: sessions.count)
            }
        }
        .inkList()
        .navigationTitle(Copy.text("week.methods"))
    }
}

/// The draft for one session, to check, change and share.
struct MethodsView: View {
    let id: Session.ID
    @State private var text = ""
    @State private var offer: UndoOffer?
    @State private var smoothed: Smoothed?
    @State private var isSmoothing = false
    @State private var hasNothingToSmooth = false
    @FocusState private var isFocused: Bool
    @Environment(MyWeek.self) private var week

    struct Smoothed: Identifiable {
        let id = UUID()
        let text: String
    }

    /// As the record says it now.
    private var written: String { week.log[id].map { MethodsWriter().text($0) } ?? "" }

    var body: some View {
        let isChanged = text != written
        VStack(alignment: .leading, spacing: 14) {
            Text(Copy.text("week.methods.about")).font(.callout).foregroundStyle(Look.faintInk)
            TextEditor(text: $text)
                .scrollContentBackground(.hidden)
                .focused($isFocused)
                .padding(12)
                .background(Look.card, in: SketchBox())
                .overlay { SketchBox().stroke(Look.ink, lineWidth: Look.line) }
                .accessibilityLabel(Copy.text("week.methods.draft"))
            if hasNothingToSmooth { Text(Copy.text("week.methods.smooth.none")).font(.callout) }
            if isChanged {
                Button { rewrite() } label: { Text(Copy.text("week.methods.again")).frame(maxWidth: .infinity) }
                    .buttonStyle(InkButtonStyle())
            } else if OnDeviceWriter.smoother() != nil {
                Button { Task { await smooth() } } label: {
                    Text(Copy.text(isSmoothing ? "week.methods.smoothing" : "week.methods.smooth")).frame(maxWidth: .infinity)
                }
                .buttonStyle(InkButtonStyle())
                .disabled(isSmoothing)
            }
        }
        .padding(16)
        .background { PageBackground() }
        .foregroundStyle(Look.ink)
        .offersUndo($offer)
        .navigationTitle(week.log[id].map { MyWeekText().name($0) } ?? "")
        .navigationBarTitleDisplayMode(.inline)
        .toolbar {
            ToolbarItemGroup(placement: .primaryAction) {
                if isFocused { Button(Copy.text("week.pick.done")) { isFocused = false } }
                SharePaperMenu(paper: Paper(title: Copy.text("week.methods.draft"), subtitle: "", parts: [.init(lines: [text])]))
            }
        }
        .sheet(item: $smoothed) { SmoothedSheet(text: $0.text) { text = $0 } }
        .onAppear { if text.isEmpty { text = week.draft(of: id) ?? written } }
        // Saved a moment after the typing stops, and when the page closes.
        .task(id: text) {
            try? await Task.sleep(for: .seconds(1))
            if !Task.isCancelled { save() }
        }
        .onDisappear(perform: save)
    }

    private func save() {
        guard !text.isEmpty, week.log[id] != nil else { return }
        week.saveDraft(text == written ? nil : text, of: id)
    }

    private func rewrite() {
        let old = text
        text = written
        offer = UndoOffer(words: Copy.text("week.methods.rewritten")) { text = old }
    }

    /// Each paragraph is checked on its own, and one that changes any fact keeps its plain wording.
    private func smooth() async {
        guard let smoother = OnDeviceWriter.smoother(), let session = week.log[id] else { return }
        isSmoothing = true
        defer { isSmoothing = false }
        let paragraphs = MethodsWriter().paragraphs(session)
        let plain = MethodsWriter.text(paragraphs)
        var result: [String] = []
        for paragraph in paragraphs {
            let old = MethodsWriter.text([paragraph])
            let new = paragraph.count > 1 ? await smoother.reword(old) : nil
            result.append(new.flatMap { WordingCheck.accept($0, for: paragraph) } ?? old)
        }
        let joined = result.joined(separator: "\n\n")
        // Someone may have typed in the meantime. Their words win.
        guard !Task.isCancelled, text == plain else { return }
        hasNothingToSmooth = joined == plain
        if joined != plain { smoothed = Smoothed(text: joined) }
    }
}

/// Shows the new wording first. It replaces the draft only after a yes.
private struct SmoothedSheet: View {
    let text: String
    let use: (String) -> Void
    @Environment(\.dismiss) private var dismiss

    var body: some View {
        NavigationStack {
            ScrollView { Text(text).textSelection(.enabled).sketchCard().padding(16) }
                .background { PageBackground() }
                .foregroundStyle(Look.ink)
                .navigationTitle(Copy.text("week.methods.smoothed"))
                .navigationBarTitleDisplayMode(.inline)
                .safeAreaInset(edge: .bottom) {
                    VStack(spacing: 12) {
                        Button {
                            use(text)
                            dismiss()
                        } label: { Text(Copy.text("week.methods.use")).frame(maxWidth: .infinity) }
                            .buttonStyle(InkButtonStyle(isProminent: true))
                        Button { dismiss() } label: { Text(Copy.text("week.methods.keep")).frame(maxWidth: .infinity) }
                            .buttonStyle(InkButtonStyle())
                    }
                    .padding(16)
                }
        }
        .tint(Look.accent)
    }
}
