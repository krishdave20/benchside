import SwiftUI

/// "What might they ask?" It lists what the notes leave out, and nothing else.
struct GapsView: View {
    let id: LabMeeting.ID
    @State private var writing: WordsRequest?
    @State private var offer: UndoOffer?
    @Environment(MyWeek.self) private var week
    @Environment(ProtocolDesk.self) private var desk

    var body: some View {
        let gaps = week.meeting(id).map { week.gaps(for: $0, runs: desk.everyRun) } ?? []
        List {
            Text(Copy.text(gaps.isEmpty ? "week.gaps.none" : "week.gaps.about")).foregroundStyle(Look.faintInk).onPage()
            ForEach(Array(gaps.enumerated()), id: \.element.id) { index, gap in
                row(gap).onSheet(row: index, of: gaps.count, hasIcon: false)
            }
        }
        .inkList()
        .offersUndo($offer)
        .navigationTitle(Copy.text("week.gaps"))
        .navigationBarTitleDisplayMode(.inline)
        .asksForWords($writing)
    }

    private func row(_ gap: RecordGap) -> some View {
        let words = MeetingText().words(gap, in: gap.source.session.flatMap { week.log[$0] })
        return VStack(alignment: .leading, spacing: 10) {
            NavigationLink { SourcePage(source: gap.source) } label: { Text(words).frame(minHeight: 44) }
            Wrap(isCentered: false) {
                Button(Copy.text("week.gaps.note")) {
                    writing = WordsRequest(title: Copy.text("week.gaps.note"), about: words) { note in
                        week.log.writeNote(note, in: gap.source.session)
                        week.change(id) { $0.hiddenGaps.insert(gap.id) }
                    }
                }
                .buttonStyle(InkButtonStyle())
                Button(Copy.text("week.gaps.hide")) {
                    week.change(id) { $0.hiddenGaps.insert(gap.id) }
                    offer = UndoOffer(words: Copy.text("week.gaps.hidden")) { [week, id] in week.change(id) { $0.hiddenGaps.remove(gap.id) } }
                }
                .buttonStyle(InkButtonStyle())
            }
        }
    }
}
