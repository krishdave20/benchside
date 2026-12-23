import SwiftUI

/// Every finished run of one protocol, newest first.
struct PastRunsView: View {
    let protocolID: UUID
    @Environment(ProtocolDesk.self) private var desk
    @Environment(SessionLog.self) private var log
    @Environment(\.dismiss) private var dismiss
    @State private var offer: UndoOffer?

    var body: some View {
        let runs = desk.finished(of: protocolID)
        NavigationStack {
            List {
                Text(Copy.text(runs.isEmpty ? "past.none" : "past.hint")).foregroundStyle(Look.faintInk).onPage(.first)
                ForEach(Array(runs.enumerated()), id: \.element.id) { index, item in
                    NavigationLink { PastRunPage(id: item.id) } label: { PastRunRow(item: item) }
                        .onSheet(row: index, of: runs.count)
                        .swipeActions { deleteButton(item) }
                        .contextMenu { deleteButton(item) }
                }
            }
            .inkList()
            .offersUndo($offer)
            .navigationTitle(Copy.text("past.title"))
            .navigationBarTitleDisplayMode(.inline)
            .toolbar { ToolbarItem(placement: .confirmationAction) { Button(Copy.text("protocol.done")) { dismiss() } } }
        }
        .tint(Look.accent)
    }

    private func deleteButton(_ item: FollowedRun) -> some View {
        Button(role: .destructive) {
            offer = desk.delete(item, isInSession: !desk.outside(log).contains { $0.id == item.id })
        } label: { Label(Copy.text("past.delete"), systemImage: "trash") }
    }
}

private struct PastRunRow: View {
    let item: FollowedRun
    private let text = RunText()

    var body: some View {
        VStack(alignment: .leading, spacing: 2) {
            Text(CompareText.moment(item)).font(.headline)
            Text(text.tally(item.run.tally).joined(separator: ", ")).font(.subheadline).foregroundStyle(Look.faintInk)
            if item.run.hasNotes { Label(Copy.text("past.hasNotes"), systemImage: "note.text").font(.subheadline) }
        }
        .monospacedDigit()
        .accessibilityElement(children: .combine)
    }
}

/// One run: what was done, when, and what was written down. The Notebook opens it for one still under way too.
struct PastRunPage: View {
    let id: UUID
    @Environment(ProtocolDesk.self) private var desk
    @State private var again: RunLink?
    @State private var following: RunLink?
    private let text = RunText()

    var body: some View {
        // Gone for a moment if it is deleted elsewhere.
        if let item = desk[id] {
            ScrollView {
                VStack(alignment: .leading, spacing: 14) { content(item) }
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .padding(20)
            }
            .background { PageBackground() }
            .foregroundStyle(Look.ink)
            .navigationTitle(item.name)
            .navigationBarTitleDisplayMode(.inline)
            .startsAgain($again)
        }
    }

    @ViewBuilder private func content(_ item: FollowedRun) -> some View {
        VStack(alignment: .leading, spacing: 4) {
            Text(CompareText.moment(item)).font(Look.title(.title2)).accessibilityAddTraits(.isHeader)
            if let end = item.run.endedAt { Text(Copy.text("past.ended", SessionText().moment(end))).foregroundStyle(Look.faintInk) }
            ForEach(text.tally(item.run.tally), id: \.self) { Text($0) }
        }
        .monospacedDigit()
        Button { if item.run.isEnded { again = RunLink(id: item.id) } else { following = RunLink(id: item.id) } } label: {
            Label(Copy.text(item.run.isEnded ? "past.again" : "protocol.run.resume"), systemImage: item.run.isEnded ? "arrow.clockwise" : "play.fill")
                .frame(maxWidth: .infinity)
        }
        .buttonStyle(InkButtonStyle(isProminent: true))
        .fullScreenCover(item: $following) { FollowView(id: $0.id) }
        if item.run.isEnded, !desk.comparable(to: item).isEmpty {
            NavigationLink { CompareView(id: item.id) } label: {
                Label(Copy.text("compare.open"), systemImage: "arrow.left.arrow.right").frame(maxWidth: .infinity)
            }
            .buttonStyle(InkButtonStyle())
        }
        UsedBottles(bottles: item.bottles ?? [])
        if item.run.hasNoteOnRun { notes(item.run.notesOnRun).sketchCard() }
        ForEach(item.run.steps) { step in
            VStack(alignment: .leading, spacing: 8) {
                StepCard(step: step.step, number: item.run.number(of: step))
                if step.isSettled || item.run.isEnded {
                    Label(text.outcome(step.outcome) ?? Copy.text("past.notReached"), systemImage: text.symbol(step.outcome))
                        .font(.subheadline).foregroundStyle(Look.faintInk)
                }
                if let timer = item.timers[step.id], let program = step.step.timer,
                    let words = SessionText().detail(.timer(TimerEvent(timer: timer, name: nil, kind: .started(program)))) {
                    Label(words, systemImage: "timer").font(.subheadline).foregroundStyle(Look.faintInk)
                }
                if step.planned == nil { Text(Copy.text("past.added")).font(.subheadline).foregroundStyle(Look.faintInk) }
                if let planned = step.planned, planned != step.step { DifferenceRow(difference: .changed(from: planned, to: step.step)) }
                notes(item.run.notes(on: step.id))
            }
            .sketchCard()
        }
    }

    private func notes(_ notes: [String]) -> some View {
        ForEach(Array(notes.enumerated()), id: \.offset) { Label($0.element, systemImage: "note.text") }
            .frame(maxWidth: .infinity, alignment: .leading)
    }
}

/// On a protocol's page, once it has been run.
struct PastRunsButton: View {
    let protocolID: UUID
    @Environment(ProtocolDesk.self) private var desk
    @State private var isOpen = false

    var body: some View {
        let count = desk.finished(of: protocolID).count
        // A group, so the sheet stays open if the last one is deleted.
        Group {
            if count > 0 {
                PlanLink(title: Copy.text("past.title"), detail: ProtocolText().counted("past.count", count)) { isOpen = true }
            }
        }
        .sheet(isPresented: $isOpen) { PastRunsView(protocolID: protocolID) }
    }
}
