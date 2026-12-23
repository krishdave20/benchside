import SwiftUI

/// The plan for one meeting: talking points in the order they are said.
struct MeetingView: View {
    let id: LabMeeting.ID
    @State private var writing: WordsRequest?
    @State private var offer: UndoOffer?
    @State private var editing: LabMeeting?
    @State private var isPicking = false
    @State private var isPracticing = false
    @State private var source: LabMeeting.Source?
    @Environment(MyWeek.self) private var week
    @Environment(ProtocolDesk.self) private var desk
    @Environment(\.dismiss) private var dismiss

    private var text: MyWeekText { MyWeekText(mentor: week.mentor) }

    var body: some View {
        List {
            WeekNotice()
            if let meeting = week.meeting(id) {
                top(meeting).onPage()
                ForEach(meeting.sections, id: \.self) { section in
                    WeekTitle(text.section(section))
                    points(section, of: meeting)
                    Button { write(in: section) } label: {
                        Label(Copy.text("week.point.add"), systemImage: "plus").frame(minHeight: 44)
                    }
                    .buttonStyle(.borderless)
                    .tint(Look.accent)
                    .accessibilityLabel("\(Copy.text("week.point.add")), \(text.section(section))")
                    .onPage()
                }
                links(meeting)
            }
        }
        .inkList()
        .offersUndo($offer)
        .navigationTitle(week.meeting(id).map { Copy.text($0.kind == .presenting ? "week.meeting.presenting" : "week.meeting.kind.\($0.kind.rawValue)") } ?? "")
        .navigationBarTitleDisplayMode(.inline)
        .toolbar { if let meeting = week.meeting(id) { tools(meeting) } }
        .asksForWords($writing)
        .sheet(item: $editing) { MeetingEditor(meeting: $0) }
        .sheet(isPresented: $isPicking) { PickMaterialSheet(id: id) }
        .fullScreenCover(isPresented: $isPracticing) { PracticeView(id: id) }
        .navigationDestination(item: $source) { SourcePage(source: $0) }
    }

    private func top(_ meeting: LabMeeting) -> some View {
        VStack(alignment: .leading, spacing: 16) {
            Text(text.when(meeting)).font(Look.title(.title2)).monospacedDigit()
            MeetingCalendarCard(meeting: meeting)
            let canStart = meeting.points.isEmpty && !week.material(for: meeting, runs: desk.everyRun).items.isEmpty
            if canStart {
                Button { offer = week.startFromWeek(id, runs: desk.everyRun) } label: {
                    Label(Copy.text("week.pick.all"), systemImage: "text.badge.plus").frame(maxWidth: .infinity)
                }
                .buttonStyle(InkButtonStyle(isProminent: true))
            }
            Button { isPicking = true } label: {
                Label(Copy.text("week.pick.record"), systemImage: "book.closed").frame(maxWidth: .infinity)
            }
            .buttonStyle(InkButtonStyle(isProminent: meeting.points.isEmpty && !canStart))
            if !meeting.points.isEmpty {
                Button { isPracticing = true } label: {
                    Label(Copy.text("week.practice"), systemImage: "play").frame(maxWidth: .infinity)
                }
                .buttonStyle(InkButtonStyle(isProminent: true))
            }
        }
    }

    private func links(_ meeting: LabMeeting) -> some View {
        Group {
            WeekTitle(Copy.text("week.meeting.more"))
            NavigationLink { GapsView(id: id) } label: {
                WeekRow(
                    title: Copy.text("week.gaps"), symbol: "questionmark.circle",
                    count: week.gaps(for: meeting, runs: desk.everyRun).count)
            }
            .onSheet(row: 0, of: 2)
            NavigationLink { AfterMeetingView(id: id) } label: { WeekRow(title: Copy.text("week.after"), symbol: "square.and.pencil") }
                .onSheet(row: 1, of: 2)
        }
    }

    @ToolbarContentBuilder private func tools(_ meeting: LabMeeting) -> some ToolbarContent {
        ToolbarItemGroup(placement: .primaryAction) {
            if !meeting.points.isEmpty { SharePaperMenu(paper: MeetingText(week: text).paper(meeting)) }
            Button { editing = meeting } label: { Label(Copy.text("week.meeting.edit"), systemImage: "slider.horizontal.3") }
        }
    }

    // MARK: Points

    private func points(_ section: LabMeeting.Section, of meeting: LabMeeting) -> some View {
        let points = meeting.points(in: section)
        return ForEach(Array(points.enumerated()), id: \.element.id) { index, point in
            HStack(spacing: 8) {
                Button { edit(point) } label: {
                    Text(point.words)
                        .multilineTextAlignment(.leading)
                        .frame(maxWidth: .infinity, minHeight: 44, alignment: .leading)
                        .contentShape(Rectangle())
                }
                .buttonStyle(.borderless)
                .foregroundStyle(Look.ink)
                .accessibilityHint(Copy.text("week.point.edit"))
                MoreMenu(about: point.words) { menu(point, index, of: points.count) }
            }
            .swipeActions {
                Button(role: .destructive) { offer = week.removePoint(point, from: id) } label: {
                    Label(Copy.text("entry.delete"), systemImage: "trash")
                }
            }
            .onSheet(row: index, of: points.count, hasIcon: false)
        }
        .onMove { from, to in week.change(id) { $0.move(in: section, from: from, to: to) } }
    }

    @ViewBuilder private func menu(_ point: LabMeeting.Point, _ index: Int, of count: Int) -> some View {
        Button { edit(point) } label: { Label(Copy.text("week.point.edit"), systemImage: "pencil") }
        if let source = point.source {
            Button { self.source = source } label: { Label(Copy.text("week.point.source"), systemImage: "book.closed") }
        }
        // The same as dragging, for anyone who can't.
        if index > 0 {
            Button { week.change(id) { $0.move(point.id, by: -1) } } label: { Label(Copy.text("week.point.up"), systemImage: "arrow.up") }
        }
        if index < count - 1 {
            Button { week.change(id) { $0.move(point.id, by: 1) } } label: { Label(Copy.text("week.point.down"), systemImage: "arrow.down") }
        }
        Button(role: .destructive) { offer = week.removePoint(point, from: id) } label: {
            Label(Copy.text("entry.delete"), systemImage: "trash")
        }
    }

    private func write(in section: LabMeeting.Section) {
        writing = WordsRequest(title: text.section(section)) { week.write($0, in: section, of: id) }
    }

    private func edit(_ point: LabMeeting.Point) {
        writing = WordsRequest(title: Copy.text("week.point.edit"), words: point.words) { words in
            week.change(id) { $0.reword(point.id, words) }
        }
    }
}

/// Everything in the record since the last meeting, to tick what is worth saying.
struct PickMaterialSheet: View {
    let id: LabMeeting.ID
    /// Points unticked while this is open, so ticking one again brings back its own wording.
    @State private var setAside: [LabMeeting.Source: LabMeeting.Point] = [:]
    @Environment(MyWeek.self) private var week
    @Environment(ProtocolDesk.self) private var desk
    @Environment(\.dismiss) private var dismiss

    var body: some View {
        let text = MyWeekText(mentor: week.mentor)
        NavigationStack {
            List {
                if let meeting = week.meeting(id) {
                    let material = week.material(for: meeting, runs: desk.everyRun)
                    Text(Copy.text("week.pick.since", MeetingText(week: text).day(week.gatheringStart(of: meeting))))
                        .foregroundStyle(Look.faintInk)
                        .onPage()
                    if material.items.isEmpty { Text(Copy.text("week.pick.empty")).onPage() }
                    ForEach(meeting.kind.sections, id: \.self) { section in
                        let items = material.items(in: section)
                        if !items.isEmpty {
                            WeekTitle(text.section(section))
                            ForEach(Array(items.enumerated()), id: \.element.id) { index, item in
                                row(item, in: meeting).onSheet(row: index, of: items.count)
                            }
                        }
                    }
                }
            }
            .inkList()
            .navigationTitle(Copy.text("week.pick.record"))
            .navigationBarTitleDisplayMode(.inline)
            .toolbar { ToolbarItem(placement: .confirmationAction) { Button(Copy.text("week.pick.done")) { dismiss() } } }
        }
        .tint(Look.accent)
    }

    private func row(_ item: MeetingMaterial.Item, in meeting: LabMeeting) -> some View {
        let picked = meeting.points.first { $0.source == item.source }
        return Button {
            if let picked {
                setAside[item.source] = picked
                week.change(id) { $0.remove(picked.id) }
            } else {
                let point = setAside[item.source] ?? .init(item.section, MeetingText().words(item), source: item.source)
                week.change(id) { $0.add(point) }
            }
        } label: {
            HStack(alignment: .firstTextBaseline, spacing: 12) {
                Image(systemName: picked == nil ? "circle" : "checkmark.circle.fill").font(.title2).foregroundStyle(Look.accent)
                VStack(alignment: .leading, spacing: 3) {
                    Text(MeetingText().words(item)).multilineTextAlignment(.leading)
                    if case .entry = item.what {
                        Text(SessionText().moment(item.at)).font(.footnote).foregroundStyle(Look.faintInk)
                    }
                }
            }
            .frame(maxWidth: .infinity, minHeight: 44, alignment: .leading)
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .accessibilityAddTraits(picked == nil ? [] : .isSelected)
    }
}

/// The part of the record a talking point came from.
struct SourcePage: View {
    let source: LabMeeting.Source
    @Environment(MyWeek.self) private var week
    @Environment(ProtocolDesk.self) private var desk

    var body: some View {
        let entry = source.entry.flatMap(week.log.entry)
        let session = source.session.flatMap { week.log[$0] }
        let run = source.run.flatMap { desk[$0] }
        List {
            if let entry { EntryRow(entry: entry, showsDay: true).onSheet() }
            if let session {
                NavigationLink(value: NotebookPage.session(session.id)) {
                    Label(MyWeekText().name(session), systemImage: "book.closed").frame(minHeight: 44)
                }
                .onSheet()
            }
            if let run {
                WeekTitle(run.name)
                NavigationLink(value: NotebookPage.run(run.id)) {
                    VStack(alignment: .leading, spacing: 6) {
                        Text(SessionText().moment(run.run.startedAt)).foregroundStyle(Look.faintInk)
                        ForEach(RunText().tally(run.run.tally), id: \.self) { Text($0) }
                    }
                    .frame(minHeight: 44)
                }
                .onSheet()
            }
            if entry == nil, session == nil, run == nil { Text(Copy.text("week.source.gone")).onPage() }
        }
        .inkList()
        .undoBar()
        .navigationTitle(Copy.text("week.source"))
        .navigationBarTitleDisplayMode(.inline)
    }
}
