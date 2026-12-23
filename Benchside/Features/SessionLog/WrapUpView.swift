import SwiftUI

/// Ending a session: what was done and what is still going, then a short goodbye.
struct WrapUpView: View {
    enum Stage: Hashable, Identifiable {
        /// Nothing has ended yet. Only the button ends it.
        case asking
        case ended(Session)
        var id: Self { self }
    }

    /// Where a tap leads. This closes first, and `leave` hears about it before that.
    enum Way: Hashable {
        case record(Session.ID), run(ProtocolRun.ID), timer(TimerRun.ID), page(HomePage)
    }

    let timers: TimerSet
    let leave: (Way) -> Void
    @State private var stage: Stage
    @State private var line = Int.random(in: 1...SessionText.doneLines)
    @Environment(SessionLog.self) private var log
    @Environment(TopicBook.self) private var topics
    @Environment(ItemKeeper<PlateSheet>.self) private var plates: ItemKeeper<PlateSheet>?
    @Environment(ItemKeeper<MixSheet>.self) private var mixes: ItemKeeper<MixSheet>?
    @Environment(ProtocolDesk.self) private var desk
    @Environment(\.dismiss) private var dismiss
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    private let text = SessionText()

    init(stage: Stage, timers: TimerSet, leave: @escaping (Way) -> Void) {
        _stage = State(initialValue: stage)
        self.timers = timers
        self.leave = leave
    }

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 20) {
                switch stage {
                case .asking:
                    title(Copy.text("wrap.title"))
                    if let session = log.current { SessionCounts(session: session).sketchCard() }
                    looseEnds
                case .ended(let session):
                    goodbye(session)
                    looseEnds
                    LeavingCard()
                }
            }
            .padding(20)
            .padding(.top, 12)
        }
        .safeAreaInset(edge: .bottom) { buttons.padding(16).footOfPage() }
        .background { PageBackground() }
        .foregroundStyle(Look.ink)
        .presentationBackground(Look.page)
        .animation(reduceMotion ? nil : .snappy, value: stage)
        .buzzes(.success, trigger: stage)
    }

    private func title(_ words: String) -> some View {
        Text(words).font(Look.title()).accessibilityAddTraits(.isHeader)
    }

    private func goodbye(_ session: Session) -> some View {
        VStack(alignment: .leading, spacing: 20) {
            HStack(spacing: 16) {
                Labware(kind: .flask, mood: .happy).frame(width: 90, height: 108).lands()
                VStack(alignment: .leading, spacing: 8) {
                    title(Copy.text("wrap.done.title", text.duration(session.duration(at: .now))))
                        .accessibilityLabel(
                            Copy.text("wrap.done.title", text.duration(session.duration(at: .now), spoken: true)))
                    Text(Copy.text("wrap.done.line.\(line)")).font(.title3).foregroundStyle(Look.faintInk)
                }
            }
            SessionCounts(session: session).sketchCard()
            if let topic = topics.list.label(session.topic) {
                Label(Copy.text("topic.filed", topic), systemImage: "bookmark.fill").font(.headline).sketchCard()
            }
        }
    }

    // MARK: Loose ends

    private var looseEnds: some View {
        let ends = Session.looseEnds(timers, at: .now)
        let started = plates?.items.map(\.map).filter(\.isHalfFull) ?? []
        let runs = desk.leftOff()
        let mix = HalfDone.latest(plates: [], mixes: mixes?.items ?? [])
        return VStack(alignment: .leading, spacing: 4) {
            Text(Copy.text("wrap.loose")).font(Look.title(.title3)).accessibilityAddTraits(.isHeader)
            if ends.isEmpty, started.isEmpty, runs.isEmpty, mix == nil {
                Text(Copy.text("wrap.loose.nothing")).foregroundStyle(Look.faintInk)
            }
            ForEach(runs) { item in
                let step = [RunText().place(item.run), item.run.current?.step.name].compactMap(\.self).joined(separator: ": ")
                looseEnd(item.name, step, "list.clipboard", .run(item.id))
            }
            ForEach(ends, id: \.self) { end in
                switch end {
                case .timer(let id, let name, let endsAt):
                    let detail = endsAt.map { Copy.text("timers.ends", text.moment($0)) } ?? Copy.text("wrap.loose.waiting")
                    looseEnd(text.timers.name(name), detail, "timer", .timer(id))
                }
            }
            ForEach(started) { map in
                looseEnd(PlateText().title(map), PlateText().progress(map), "circle.grid.3x3.fill", .page(.plate(map.id)))
            }
            if case .mix(_, let next) = mix {
                looseEnd(Copy.text("mix.title"), Copy.text("protocol.run.upNext", next.name), "testtube.2", .page(.masterMix))
            }
            if !ends.isEmpty { Text(Copy.text("wrap.loose.body")).font(.callout).foregroundStyle(Look.faintInk).padding(.top, 4) }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .sketchCard()
    }

    private func looseEnd(_ name: String, _ detail: String, _ symbol: String, _ way: Way) -> some View {
        Button { go(way) } label: {
            HStack(spacing: 8) {
                Label {
                    VStack(alignment: .leading) {
                        Text(name).font(.headline)
                        Text(detail).monospacedDigit()
                    }
                    .multilineTextAlignment(.leading)
                } icon: {
                    Image(systemName: symbol).foregroundStyle(Look.accent)
                }
                Spacer(minLength: 8)
                Image(systemName: "chevron.forward").imageScale(.small).foregroundStyle(Look.faintInk).accessibilityHidden(true)
            }
            .frame(minHeight: 48)
            .contentShape(Rectangle())
            .accessibilityElement(children: .combine)
        }
        .buttonStyle(.plain)
    }

    private func go(_ way: Way) {
        leave(way)
        dismiss()
    }

    // MARK: Buttons

    private var buttons: some View {
        // One above the other once the words need the width.
        ViewThatFits(in: .horizontal) {
            HStack(spacing: 12) { buttonPair }
            VStack(spacing: 12) { buttonPair }
        }
        .environment(\.atBench, true)
    }

    @ViewBuilder private var buttonPair: some View {
        switch stage {
        case .asking:
            button("wrap.keep") { dismiss() }.buttonStyle(InkButtonStyle())
            button("session.end") {
                if let session = log.end() { stage = .ended(session) } else { dismiss() }
            }
            .buttonStyle(InkButtonStyle(isProminent: true))
        case .ended(let session):
            button("session.record") {
                go(.record(session.id))
            }
            .buttonStyle(InkButtonStyle())
            button("wrap.done") { dismiss() }.buttonStyle(InkButtonStyle(isProminent: true))
        }
    }

    private func button(_ key: String, action: @escaping () -> Void) -> some View {
        Button(action: action) { Text(Copy.text(key)).frame(maxWidth: .infinity) }
    }
}

/// How long, and how many of each thing. Things that did not happen are left out.
struct SessionCounts: View {
    let session: Session
    private let text = SessionText()

    var body: some View {
        VStack(alignment: .leading, spacing: 10) {
            row(
                Copy.text("wrap.time"), text.duration(session.duration(at: .now)),
                spoken: text.duration(session.duration(at: .now), spoken: true))
            ForEach(counts, id: \.key) { item in
                row(Copy.text(item.key), String(item.count), spoken: String(item.count))
            }
        }
    }

    private var counts: [(key: String, count: Int)] {
        func count(_ matches: (LogEntry.Content) -> Bool) -> Int { session.entries.count { matches($0.content) } }
        return [
            ("wrap.calculations", count { if case .calculation = $0 { true } else { false } }),
            ("wrap.timers", count { if case .timer(let event) = $0, case .started = event.kind { true } else { false } }),
            ("wrap.steps", count { if case .step = $0 { true } else { false } }),
            ("wrap.readings", count { if case .reading = $0 { true } else { false } }),
            ("wrap.notes", count { if case .note = $0 { true } else { false } }),
        ].filter { $0.1 > 0 }.map { (key: $0.0, count: $0.1) }
    }

    private func row(_ label: String, _ value: String, spoken: String) -> some View {
        LabeledContent(label) { Text(value).font(Look.number(.title3)).monospacedDigit().foregroundStyle(Look.ink) }
            .accessibilityElement(children: .ignore)
            .accessibilityLabel(label)
            .accessibilityValue(spoken)
    }
}
