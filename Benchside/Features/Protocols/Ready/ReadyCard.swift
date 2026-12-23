import SwiftUI

/// While following: what to get ready now, or at what time. "Got it" settles one for this run.
struct ReadyCard: View {
    let item: FollowedRun
    @Environment(ProtocolDesk.self) private var desk
    @Environment(TimerBoard.self) private var board

    var body: some View {
        // Clock times to the minute, so this doesn't need every second.
        TimelineView(.periodic(from: .now, by: 10)) { moment in
            let shown = RunOutlook(item, timers: { board.timers[$0] }, at: moment.date, leads: .saved()).ready
                .filter { $0.isDue(at: moment.date) || $0.startBy != nil }
            if !shown.isEmpty {
                VStack(alignment: .leading, spacing: 14) {
                    Text(Copy.text("protocol.ready.title")).font(Look.title(.title3)).accessibilityAddTraits(.isHeader)
                    ForEach(shown) { row($0, at: moment.date) }
                }
                .sketchCard()
            }
        }
    }

    private func row(_ ready: RunOutlook.Ready, at date: Date) -> some View {
        let text = ReadyText()
        let (preparation, step) = (ready.ahead.preparation, ready.ahead.step)
        return VStack(alignment: .leading, spacing: 8) {
            Label(text.line(preparation, step, number: ready.number), systemImage: text.symbol(preparation.kind))
                .font(.title3)
                .accessibilityLabel(text.line(preparation, step, number: ready.number, spoken: true))
            if let start = ready.startBy, start > date {
                Text(Copy.text("protocol.ready.startAt", start.formatted(date: .omitted, time: .shortened)))
                    .font(Look.number(.headline)).monospacedDigit()
            }
            Button { desk.gotReady(item.id, ready.id) } label: { Label(Copy.text("protocol.ready.gotIt"), systemImage: "checkmark") }
                .buttonStyle(InkButtonStyle())
        }
    }
}

/// How long a protocol is, and what to get ready for it, before it is started.
struct BeforeStartCard: View {
    let content: ProtocolContent

    var body: some View {
        // The materials have a card of their own on this page.
        let before = BeforeStart(materials: [], steps: content.steps)
        if !before.ready.isEmpty || !before.times.isEmpty {
            VStack(alignment: .leading, spacing: 10) {
                Text(Copy.text("protocol.before.title")).font(Look.title(.title3)).accessibilityAddTraits(.isHeader)
                TimesRows(times: before.times)
                ForEach(before.ready) { Label($0.screen, systemImage: $0.symbol).accessibilityLabel($0.spoken) }
            }
            .sketchCard()
        }
    }
}

/// On the first step: how long it is, and a way to the list.
struct BeforeStartOffer: View {
    let run: ProtocolRun
    let open: () -> Void

    var body: some View {
        let before = BeforeStart(run)
        VStack(alignment: .leading, spacing: 10) {
            TimesRows(times: before.times)
            if !(before.materials + before.ready).isEmpty {
                Button(action: open) { Label(Copy.text("protocol.before.title"), systemImage: "checklist").frame(maxWidth: .infinity) }
                    .buttonStyle(InkButtonStyle())
            }
        }
    }
}

private struct TimesRows: View {
    let times: [ProtocolText.Fact]

    var body: some View {
        ForEach(times) { Label($0.screen, systemImage: $0.symbol).font(.subheadline).foregroundStyle(Look.faintInk) }
    }
}

/// Everything the protocol lists, to tick off one at a time. The ticks belong to this run.
struct BeforeStartSheet: View {
    let id: UUID
    @Environment(ProtocolDesk.self) private var desk
    @Environment(\.dismiss) private var dismiss

    var body: some View {
        NavigationStack {
            ScrollView {
                if let item = desk[id] {
                    let before = BeforeStart(item.run)
                    VStack(alignment: .leading, spacing: 8) {
                        TimesRows(times: before.times)
                        if !before.materials.isEmpty { GetOutRows(source: .run(id)).padding(.top, 10) }
                        section("protocol.ready.title", before.ready, item)
                    }
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .padding(20)
                }
            }
            .background { PageBackground() }
            .foregroundStyle(Look.ink)
            .navigationTitle(Copy.text("protocol.before.title"))
            .navigationBarTitleDisplayMode(.inline)
            .toolbar { ToolbarItem(placement: .confirmationAction) { Button(Copy.text("protocol.done")) { dismiss() } } }
        }
        .tint(Look.accent)
    }

    @ViewBuilder private func section(_ title: String, _ lines: [BeforeStart.Line], _ item: FollowedRun) -> some View {
        if !lines.isEmpty {
            Text(Copy.text(title)).font(Look.title(.title3)).accessibilityAddTraits(.isHeader).padding(.top, 10)
            ForEach(lines) { line in
                let isReady = item.isReady(line.id)
                Button { desk.gotReady(id, line.id, !isReady) } label: {
                    Label(line.screen, systemImage: isReady ? "checkmark.circle.fill" : "circle")
                        .font(.title3).strikethrough(isReady)
                        .frame(maxWidth: .infinity, minHeight: 52, alignment: .leading)
                        .contentShape(Rectangle())
                }
                .buttonStyle(.plain)
                .accessibilityLabel(line.spoken)
                .accessibilityAddTraits(isReady ? .isSelected : [])
            }
        }
    }
}

/// "How did it go?", on the last page. What is written is kept with the run.
struct RunNote: View {
    let item: FollowedRun
    @Environment(ProtocolDesk.self) private var desk
    @State private var words = ""
    @FocusState private var isTyping: Bool

    var body: some View {
        VStack(alignment: .leading, spacing: 12) {
            Text(Copy.text("protocol.cue.went")).font(Look.title(.title3)).accessibilityAddTraits(.isHeader)
            ForEach(Array(item.run.notesOnRun.enumerated()), id: \.offset) { Label($1, systemImage: "pencil.line") }
            TextField("", text: $words, axis: .vertical)
                .lineLimit(2...8).padding(.vertical, 12).focused($isTyping).inkField(isFocused: isTyping)
                .accessibilityLabel(Copy.text("protocol.run.note"))
            if !words.isBlank {
                Button {
                    // Kept in the field if it couldn't be saved.
                    guard (try? desk.noteOnRun(item.id, words)) != nil else { return }
                    words = ""
                    isTyping = false
                } label: { Text(Copy.text("protocol.run.trouble.save")).frame(maxWidth: .infinity) }
                    .buttonStyle(InkButtonStyle())
            }
        }
        .sketchCard()
    }
}
