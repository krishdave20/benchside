import SwiftUI

extension View {
    /// Deletes a location. An empty one goes at once, with Undo. One with something in it asks
    /// first, and nothing in it is ever deleted.
    func deletesLocation(_ location: Binding<Location?>, deleted: @escaping (UndoOffer) -> Void) -> some View {
        modifier(DeletesLocation(location: location, deleted: deleted))
    }
}

private struct DeletesLocation: ViewModifier {
    @Binding var location: Location?
    let deleted: (UndoOffer) -> Void
    @Environment(LocationBook.self) private var book
    @State private var asking: Location?
    /// The location whose things are about to move.
    @State private var emptying: Location?

    func body(content: Content) -> some View {
        content
            .onChange(of: location) { _, new in
                guard let new else { return }
                location = nil
                if things(new) + inner(new) == 0 { delete(new) } else { asking = new }
            }
            .confirmationDialog(
                Copy.text("place.delete.title", asking?.name ?? ""),
                isPresented: Binding(get: { asking != nil }, set: { if !$0 { asking = nil } }),
                titleVisibility: .visible, presenting: asking
            ) { location in
                if things(location) > 0 {
                    Button(Copy.text("place.delete.move")) { emptying = location }
                    Button(Copy.text("place.delete.leave"), role: .destructive) { delete(location) }
                } else {
                    Button(Copy.text("place.delete.plain"), role: .destructive) { delete(location) }
                }
                Button(Copy.text("place.delete.keep"), role: .cancel) {}
            } message: { location in
                Text(LocationText().deleteMessage(things: things(location), inner: inner(location), hasSpots: location.grid != nil))
            }
            .sheet(item: $emptying) { location in
                // `placing` keeps the location that is going away out of the list.
                LocationPicker(placing: location.id, selection: nil) { delete(location, movingTo: $0) }
            }
    }

    private func things(_ location: Location) -> Int { book.count(in: location.id) }
    private func inner(_ location: Location) -> Int { book.list.locations(in: location.id).count }

    private func delete(_ location: Location, movingTo other: UUID? = nil) {
        let undo = book.remove(location.id, movingThingsTo: other)
        deleted(UndoOffer(words: Copy.text("place.deleted", location.name), undo: undo))
    }
}
