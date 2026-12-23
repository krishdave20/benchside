import SwiftUI

/// On the label of a bottle that is in a box: opens the box, and a tap on a spot moves the bottle
/// there at once. The location line above it belongs to the form, and waits for Save.
struct MoveButton: View {
    let bottle: Stock
    /// Gets the new place, and the old one again after an undo.
    let moved: (Place) -> Void
    @Binding var offer: UndoOffer?
    @Environment(LocationBook.self) private var book
    @State private var isPicking = false

    var body: some View {
        if book.list[bottle.location]?.grid != nil {
            Button { isPicking = true } label: {
                Label(Copy.text("place.move"), systemImage: "arrow.up.and.down.and.arrow.left.and.right")
                    .font(Tape.marker(20))
                    .frame(minHeight: 44)
                    .contentShape(Rectangle())
            }
            .foregroundStyle(Tape.pen)
            .sheet(isPresented: $isPicking) {
                PlacePicker(selection: bottle.place, thing: bottle.id) { place in
                    // The picker has asked about a spot that was in use.
                    if let done = book.movingNow(bottle, to: place, moved: moved) { offer = done }
                }
            }
        }
    }
}

extension LocationBook {
    /// Moves a saved bottle, and says how to get it back. Nil if nothing moved.
    func movingNow(_ bottle: Stock, to place: Place, moved: @escaping (Place) -> Void) -> UndoOffer? {
        guard self.place(of: bottle.id) != place, let undo = try? trade(bottle.id, to: place) else { return nil }
        moved(place)
        let there = list.label(place) ?? Copy.text("place.none")
        return UndoOffer(words: Copy.text("place.moved", bottle.name, there)) { [self] in
            undo()
            if let back = self.place(of: bottle.id) { moved(back) }
        }
    }
}
