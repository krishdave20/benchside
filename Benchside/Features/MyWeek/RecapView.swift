import SwiftUI

/// The last days on one page: what was done, seen and planned, and what the notes leave out. Every
/// line is a fact from the record or the person's own words, so there is nothing here to reword.
struct Recap {
    struct Line: Identifiable, Hashable {
        let id: String
        let words: String
    }

    struct Part: Identifiable, Hashable {
        let id: String
        let heading: String
        let lines: [Line]
    }

    let parts: [Part]

    init(_ material: MeetingMaterial, gaps: [RecordGap], sessions: [Session], text: MyWeekText) {
        let meeting = MeetingText(week: text)
        var parts = LabMeeting.Section.allCases.map { section in
            Part(id: section.rawValue, heading: text.section(section), lines: material.items(in: section).map { item in
                let ids = [item.source.session, item.source.run, item.source.entry].map { $0?.uuidString ?? "" }
                return Line(id: ([section.rawValue] + ids).joined(separator: "."), words: meeting.words(item))
            })
        }
        parts.append(Part(id: "gaps", heading: Copy.text("recap.gaps"), lines: gaps.map { gap in
            Line(id: gap.id, words: meeting.words(gap, in: sessions.first { $0.id == gap.source.session }))
        }))
        self.parts = parts.filter { !$0.lines.isEmpty }
    }

    func paper(title: String, subtitle: String, without leftOut: Set<String>) -> Paper {
        Paper(title: title, subtitle: subtitle, parts: parts.compactMap { part in
            let lines = part.lines.filter { !leftOut.contains($0.id) }.map(\.words)
            return lines.isEmpty ? nil : .init(heading: part.heading, lines: lines, isList: true)
        })
    }
}

/// The page to check before it is shared. A tap leaves a line out.
struct RecapView: View {
    @State private var days = 7
    @State private var leftOut: Set<String> = []
    @Environment(MyWeek.self) private var week
    @Environment(ProtocolDesk.self) private var desk

    var body: some View {
        let recap = recap
        List {
            VStack(alignment: .leading, spacing: 4) {
                QuietMenu("recap.span", value: $days, choices: [7, 14, 30]) { Copy.text("recap.days", String($0)) }
                ListNote(words: Copy.text(recap.parts.isEmpty ? "recap.empty" : "recap.about"), labware: .clipboard, isEmpty: recap.parts.isEmpty)
            }
            .onPage(.first)
            ForEach(recap.parts) { part in
                SheetTitle(words: part.heading)
                ForEach(Array(part.lines.enumerated()), id: \.element.id) { index, line in
                    row(line).onSheet(row: index, of: part.lines.count)
                }
            }
        }
        .inkList()
        .navigationTitle(Copy.text("recap.title"))
        .navigationBarTitleDisplayMode(.inline)
        .toolbar {
            let paper = recap.paper(title: Copy.text("recap.title"), subtitle: span, without: leftOut)
            if !paper.parts.isEmpty { ToolbarItem(placement: .primaryAction) { SharePaperMenu(paper: paper) } }
        }
    }

    private var start: Date {
        let calendar = Calendar.current
        return calendar.startOfDay(for: calendar.date(byAdding: .day, value: 1 - days, to: week.now()) ?? week.now())
    }

    private var span: String {
        func day(_ date: Date) -> String { date.formatted(.dateTime.day().month().year()) }
        return Copy.text("recap.from", day(start), day(week.now()))
    }

    private var recap: Recap {
        let (sessions, now) = (week.sessions, week.now())
        return Recap(
            MeetingMaterial(sessions: sessions, notes: week.log.notes, runs: desk.everyRun, since: start, until: now, mark: week.mark),
            gaps: RecordGap.find(sessions: sessions, runs: desk.everyRun, since: start, until: now), sessions: sessions,
            text: MyWeekText(mentor: week.mentor))
    }

    private func row(_ line: Recap.Line) -> some View {
        let isIn = !leftOut.contains(line.id)
        return Button { leftOut.formSymmetricDifference([line.id]) } label: {
            HStack(alignment: .firstTextBaseline, spacing: 12) {
                Image(systemName: isIn ? "checkmark.circle.fill" : "circle").font(.title2).foregroundStyle(Look.accent)
                Text(line.words).multilineTextAlignment(.leading).foregroundStyle(isIn ? Look.ink : Look.faintInk)
            }
            .frame(maxWidth: .infinity, minHeight: 44, alignment: .leading)
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .accessibilityAddTraits(isIn ? .isSelected : [])
    }
}
