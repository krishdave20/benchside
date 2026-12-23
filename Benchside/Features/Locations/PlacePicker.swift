import SwiftUI

/// Picks where a thing is, one step at a time: the fridge, the box in it, a spot in the box. Any
/// step can be the last, and a new location can be made at each.
struct PlacePicker: View {
    let selection: Place
    /// The thing being placed, if it is saved already.
    let thing: UUID?
    let picked: (Place) -> Void

    @Environment(LocationBook.self) private var book
    @Environment(ItemKeeper<Stock>.self) private var shelf
    @Environment(LabThings.self) private var lab
    @Environment(\.dismiss) private var dismiss
    @Environment(\.staysStill) private var staysStill
    /// The location this step looks into. Nil at the start.
    @State private var at: UUID?
    @State private var typed = ""
    @State private var adding: LocationDraft?
    /// A spot that is in use.
    @State private var taken: Taken?
    @FocusState private var isTyping: Bool

    private struct Taken { let place: Place, other: UUID }

    init(selection: Place, thing: UUID?, picked: @escaping (Place) -> Void) {
        self.selection = selection
        self.thing = thing
        self.picked = picked
        _at = State(initialValue: selection.location)
    }

    var body: some View {
        let here = book.list[at]
        NavigationStack {
            VStack(alignment: .leading, spacing: 0) {
                if let here, here.grid != nil {
                    BoxGrid(location: here, mark: selection.location == here.id ? selection.spot : nil, tapped: { tap($0, in: here) }) {
                        trail(here)
                    }
                    .padding(.horizontal, 16)
                } else {
                    trail(here).padding(.horizontal, 20)
                    List { choices(here) }.inkList(drawsPaper: false)
                }
                if let here {
                    Button { pick(Place(here.id)) } label: {
                        Text(Copy.text("place.step.keep", here.name)).frame(maxWidth: .infinity)
                    }
                    .buttonStyle(InkButtonStyle(isProminent: here.grid == nil))
                    .padding(16)
                }
            }
            .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .top)
            .background { PageBackground() }
            .foregroundStyle(Look.ink)
            .navigationTitle(Copy.text(here?.grid == nil ? "place.pick.title" : "place.step.spot"))
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) { Button(Copy.text("place.cancel")) { dismiss() } }
            }
            .sheet(item: $adding) { draft in LocationEditor(draft: draft) { go(to: $0.id) } }
        }
        .tint(Look.accent)
        .confirmationDialog(
            taken.map { LocationText().taken($0.place.spot, by: name($0.other)) } ?? "",
            isPresented: Binding(get: { taken != nil }, set: { if !$0 { taken = nil } }),
            titleVisibility: .visible, presenting: taken
        ) { taken in
            Button(LocationText().trade(swaps: thing.map(book.hasSpot) ?? false, other: name(taken.other))) { pick(taken.place) }
            Button(Copy.text("place.spot.another"), role: .cancel) {}
        }
    }

    private func name(_ thing: UUID) -> String { PlacedThings(shelf: shelf, lab: lab).name(thing) }

    // MARK: The way here

    /// Every step so far. A tap on one goes back to it.
    @ViewBuilder private func trail(_ here: Location?) -> some View {
        if let here {
            Wrap(spacing: 6, lineSpacing: 0, isCentered: false) {
                step(Copy.text("place.step.start")) { go(to: nil) }
                ForEach(book.list.path(to: here.id).reversed()) { location in
                    Image(systemName: "chevron.forward")
                        .font(.caption.bold())
                        .foregroundStyle(Look.faintInk)
                        .frame(height: 44)
                        .accessibilityHidden(true)
                    step(location.name) { go(to: location.id) }
                }
            }
            .padding(.vertical, 4)
        }
    }

    private func step(_ words: String, action: @escaping () -> Void) -> some View {
        Button(words, action: action).font(.headline).frame(minWidth: 44, minHeight: 44, alignment: .leading)
    }

    // MARK: One step

    @ViewBuilder private func choices(_ here: Location?) -> some View {
        TextField("", text: $typed, prompt: Text(Copy.text("place.pick.find")).foregroundStyle(Look.faintInk))
            .submitLabel(.done)
            .autocorrectionDisabled()
            .focused($isTyping)
            .inkField(isFocused: isTyping)
            .accessibilityLabel(Copy.text("place.pick.find"))
            .onPage()
        if let name = typed.nilIfBlank {
            found(name)
        } else {
            if let here { inner(book.list.locations(in: here.id)) } else { start }
            new(Copy.text(here == nil ? "place.add" : "place.step.new"), name: "")
        }
    }

    @ViewBuilder private var start: some View {
        row(Copy.text("place.none"), kind: nil, isPicked: book.list[selection.location] == nil, opens: false) { pick(Place()) }
            .onSheet()
        let recent = book.list.recent(3)
        // With a handful of locations, a second list of the same ones is only clutter.
        if book.list.all.count > 5, !recent.isEmpty {
            SheetTitle("place.pick.recent")
            ForEach(Array(recent.enumerated()), id: \.element.id) { index, location in
                row(book.list.trail(Place(location.id)), kind: location.kind, spoken: book.list.label(location.id),
                    isPicked: location.id == selection.location, opens: location.grid != nil) { shortcut(location) }
                    .onSheet(row: index, of: recent.count, hasIcon: location.kind != nil)
            }
            SheetTitle("place.pick.all")
        }
        inner(book.list.outline.filter { $0.depth == 0 }.map(\.location))
    }

    private func inner(_ locations: [Location]) -> some View {
        ForEach(Array(locations.enumerated()), id: \.element.id) { index, location in
            row(location.name, kind: location.kind, isPicked: location.id == selection.location, opens: true) { go(to: location.id) }
                .onSheet(row: index, of: locations.count, hasIcon: location.kind != nil)
        }
    }

    /// Typing looks everywhere, not only in this step.
    @ViewBuilder private func found(_ name: String) -> some View {
        let matches = book.list.outline.map(\.location).filter {
            Location.isSameName($0.name, name) || $0.name.localizedStandardContains(name)
        }
        ForEach(Array(matches.enumerated()), id: \.element.id) { index, location in
            row(book.list.trail(Place(location.id)), kind: location.kind, spoken: book.list.label(location.id),
                isPicked: location.id == selection.location, opens: true) { go(to: location.id) }
                .onSheet(row: index, of: matches.count, hasIcon: location.kind != nil)
        }
        new(Copy.text("place.pick.add", name), name: name)
    }

    private func new(_ words: String, name: String) -> some View {
        Button { adding = LocationDraft(name: name, inside: at) } label: {
            Label(words, systemImage: "plus").frame(maxWidth: .infinity)
        }
        .buttonStyle(InkButtonStyle())
        .onPage()
    }

    private func row(
        _ words: String, kind: LocationKind?, spoken: String? = nil, isPicked: Bool, opens: Bool, action: @escaping () -> Void
    ) -> some View {
        Button(action: action) {
            HStack(spacing: 14) {
                if let kind { KindDrawing(kind: kind).frame(width: 40, height: 40) }
                Text(words).font(.system(.title3, design: .rounded, weight: .semibold)).multilineTextAlignment(.leading)
                Spacer(minLength: 8)
                if isPicked { Image(systemName: "checkmark").font(.headline).foregroundStyle(Look.accent) }
                if opens { Image(systemName: "chevron.forward").font(.subheadline.bold()).foregroundStyle(Look.faintInk) }
            }
            .frame(minHeight: 44)
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .accessibilityLabel(spoken ?? words)
        .accessibilityAddTraits(isPicked ? .isSelected : [])
    }

    // MARK: Moving on

    private func go(to id: UUID?) {
        isTyping = false
        withAnimation(staysStill ? nil : .snappy) {
            typed = ""
            at = id
        }
    }

    /// One tap for a recent location. One with spots opens, so that a spot can be tapped.
    private func shortcut(_ location: Location) {
        if location.grid != nil { go(to: location.id) } else { pick(Place(location.id)) }
    }

    private func tap(_ well: Well, in here: Location) {
        let place = Place(here.id, well)
        if let other = book.occupant(of: place, besides: thing) { taken = Taken(place: place, other: other) } else { pick(place) }
    }

    private func pick(_ place: Place) {
        picked(place)
        dismiss()
    }
}

/// The line on a label or a form that says where the thing is.
struct PlaceField: View {
    let selection: Place
    let thing: UUID?
    var isOnTape = true
    let picked: (Place) -> Void
    @Environment(LocationBook.self) private var book
    @State private var isPicking = false

    var body: some View {
        let label = book.list.label(selection)
        Button { isPicking = true } label: {
            HStack {
                Text(label == nil ? Copy.text("place.none") : book.list.trail(selection))
                    .font(isOnTape ? Tape.marker(22) : .body)
                    .foregroundStyle(isOnTape ? (label == nil ? Tape.print : Tape.ink) : (label == nil ? Look.faintInk : Look.ink))
                    .multilineTextAlignment(.leading)
                Spacer(minLength: 8)
                Image(systemName: "chevron.forward").font(.caption.bold()).foregroundStyle(isOnTape ? Tape.pen : Look.accent)
            }
            .frame(minHeight: 44)
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .accessibilityLabel(Copy.text("place.location"))
        .accessibilityValue(label ?? Copy.text("place.none"))
        .sheet(isPresented: $isPicking) { PlacePicker(selection: selection, thing: thing, picked: picked) }
    }
}
