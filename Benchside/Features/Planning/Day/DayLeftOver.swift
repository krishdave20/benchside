import SwiftUI

/// Under the day: what does not fit, with one thing to do about each, and what waits for another day.
struct DayLeftOver: View {
    let look: DayBook.Look
    let date: Date
    @Binding var offer: UndoOffer?
    @Binding var sheet: DaySheet?
    @Environment(DayBook.self) private var book

    var body: some View {
        let left = look.day.left
        if !left.isEmpty {
            VStack(alignment: .leading, spacing: 16) {
                Text(title).font(Look.title(.title3)).accessibilityAddTraits(.isHeader)
                ForEach(left, id: \.self) { item($0) }
            }
            .frame(maxWidth: .infinity, alignment: .leading)
            .sketchCard()
            .onPage(.title)
        }
        if look.toDosLeft > 0 {
            NavigationLink { ToDosView() } label: { quiet(ProtocolText().counted("day.toDos", look.toDosLeft), "checklist") }.onPage()
        }
        let names = book.namesTomorrow
        if !names.isEmpty {
            Button { sheet = .tomorrow } label: {
                quiet(Copy.text("day.tomorrow.names", names.formatted(.list(type: .and))), "sunrise")
            }
            .buttonStyle(.plain)
            .onPage()
        }
    }

    private func quiet(_ words: String, _ symbol: String) -> some View {
        Label(words, systemImage: symbol).foregroundStyle(Look.faintInk).multilineTextAlignment(.leading)
            .frame(maxWidth: .infinity, minHeight: 44, alignment: .leading).contentShape(Rectangle())
    }

    private var title: String {
        guard let leave = book.plan.leaving(on: look.day.start) else { return Copy.text("day.left") }
        return Copy.text("day.left.before", leave.formatted(date: .omitted, time: .shortened))
    }

    @ViewBuilder private func item(_ id: UUID) -> some View {
        let name = look.name(id)
        VStack(alignment: .leading, spacing: 8) {
            HStack(alignment: .firstTextBaseline) {
                Text(name).font(.headline).frame(maxWidth: .infinity, alignment: .leading)
                MoreMenu(about: name) {
                    DayMoves(id: id, name: name, offer: $offer, isLeft: true)
                    Button(Copy.text("day.change"), systemImage: "slider.horizontal.3") { sheet = .edit(id) }
                }
            }
            switch book.fix(for: id, in: look.day, at: date) {
            case .startNow:
                fix(Copy.text("day.fix.now")) { book.replan { $0.startsAt = date } }
            case .start(let start):
                fix(Copy.text("day.fix.start", start.formatted(date: .omitted, time: .shortened))) { book.move(id) { $0.notBefore = nil } }
            case .tomorrow:
                fix(Copy.text("day.fix.tomorrow")) { book.putOff(id) }
            }
        }
    }

    private func fix(_ words: String, _ act: @escaping () -> DayBook.Undo) -> some View {
        Button { offer = UndoOffer(words: words, undo: act()) } label: { Text(words).frame(maxWidth: .infinity) }
            .buttonStyle(InkButtonStyle())
    }
}
