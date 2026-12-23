import SwiftUI

/// The one picker for every feature that keeps things somewhere. Typing finds a location, and
/// makes a new one if there is none, without leaving the form underneath.
struct LocationPicker: View {
    var title = "place.pick.title"
    var none = "place.none"
    /// A location that is being placed. It cannot go inside itself, so it is left out along with
    /// everything in it.
    var placing: UUID?
    let selection: UUID?
    let picked: (UUID?) -> Void

    @Environment(LocationBook.self) private var book
    @Environment(\.dismiss) private var dismiss
    @State private var typed = ""
    @State private var adding: LocationDraft?
    @FocusState private var isTyping: Bool

    private var lines: [LocationList.Line] {
        book.list.outline.filter { line in placing.map { book.list.canPut($0, inside: line.id) } ?? true }
    }

    var body: some View {
        NavigationStack {
            List {
                TextField("", text: $typed, prompt: Text(Copy.text("place.pick.find")).foregroundStyle(Look.faintInk))
                    .submitLabel(.done)
                    .autocorrectionDisabled()
                    .focused($isTyping)
                    .inkField(isFocused: isTyping)
                    .accessibilityLabel(Copy.text("place.pick.find"))
                    .listRowBackground(Color.clear)
                    .listRowSeparator(.hidden)
                if let name = typed.nilIfBlank { found(name) } else { everything }
            }
            .placeList(title: Copy.text(title))
            .toolbar {
                ToolbarItem(placement: .cancellationAction) { Button(Copy.text("place.cancel")) { dismiss() } }
            }
            .sheet(item: $adding) { draft in LocationEditor(draft: draft) { pick($0.id) } }
        }
        .tint(Look.accent)
    }

    // MARK: Nothing typed

    @ViewBuilder private var everything: some View {
        Section { row(Copy.text(none), isPicked: book.list[selection] == nil) { pick(nil) } }
            .listRowBackground(Look.card)
        let recent = book.list.recent(3).filter { recent in lines.contains { $0.id == recent.id } }
        // With a handful of locations, a second list of the same ones is only clutter.
        if lines.count > 5, !recent.isEmpty {
            Section(Copy.text("place.pick.recent")) {
                ForEach(recent) { location in
                    row(book.list.label(location.id) ?? location.name, isPicked: location.id == selection) { pick(location.id) }
                }
            }
            .listRowBackground(Look.card)
        }
        if lines.isEmpty {
            Text(Copy.text("place.pick.nothing")).foregroundStyle(Look.faintInk).listRowBackground(Look.card)
        } else {
            Section(Copy.text("place.pick.all")) {
                ForEach(lines) { line in
                    row(line.location.name, spoken: book.list.label(line.id), depth: line.depth, isPicked: line.id == selection) {
                        pick(line.id)
                    }
                }
            }
            .listRowBackground(Look.card)
        }
    }

    // MARK: Something typed

    @ViewBuilder private func found(_ name: String) -> some View {
        let same = lines.filter { Location.isSameName($0.location.name, name) }
        let close = lines.filter { line in
            line.location.name.localizedStandardContains(name) && !same.contains(line)
        }
        if !same.isEmpty { Section(Copy.text("place.pick.exists")) { matches(same) }.listRowBackground(Look.card) }
        if !close.isEmpty { Section { matches(close) }.listRowBackground(Look.card) }
        Section {
            Button { adding = LocationDraft(name: name) } label: {
                Label(Copy.text("place.pick.add", name), systemImage: "plus")
                    .font(.headline)
                    .frame(maxWidth: .infinity, minHeight: 52, alignment: .leading)
                    .contentShape(Rectangle())
            }
        }
        .listRowBackground(Look.card)
    }

    private func matches(_ lines: [LocationList.Line]) -> some View {
        ForEach(lines) { line in
            row(book.list.label(line.id) ?? line.location.name, isPicked: line.id == selection) { pick(line.id) }
        }
    }

    // MARK: Rows

    private func row(
        _ words: String, spoken: String? = nil, depth: Int = 0, isPicked: Bool, action: @escaping () -> Void
    ) -> some View {
        Button(action: action) {
            HStack {
                Text(words).font(.system(.title3, design: .rounded, weight: .semibold)).multilineTextAlignment(.leading)
                Spacer(minLength: 8)
                if isPicked { Image(systemName: "checkmark").font(.headline).foregroundStyle(Look.accent) }
            }
            // Deep nesting must not squeeze the name off the row.
            .padding(.leading, CGFloat(min(depth, 4)) * 20)
            .frame(minHeight: 52)
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .accessibilityLabel(spoken ?? words)
        .accessibilityAddTraits(isPicked ? .isSelected : [])
    }

    private func pick(_ id: UUID?) {
        picked(id)
        dismiss()
    }
}

extension View {
    /// The look of a page that lists locations and bottles, on sheets like the Notebook's.
    func placeSheets(title: String) -> some View {
        inkList().navigationTitle(title).navigationBarTitleDisplayMode(.inline)
    }

    /// The look of a picker of locations.
    func placeList(title: String) -> some View {
        scrollContentBackground(.hidden)
            .background { PageBackground() }
            .foregroundStyle(Look.ink)
            .navigationTitle(title)
            .navigationBarTitleDisplayMode(.inline)
    }
}

/// A row in a form that shows the location and opens the picker.
struct LocationField: View {
    let selection: UUID?
    var title = "place.location"
    var none = "place.none"
    var pickerTitle = "place.pick.title"
    var placing: UUID?
    /// Written in marker, without a box of its own.
    var isOnTape = false
    let picked: (UUID?) -> Void
    @Environment(LocationBook.self) private var book
    @State private var isPicking = false

    var body: some View {
        let label = book.list.label(selection)
        Button { isPicking = true } label: {
            let row = HStack {
                Text(label ?? Copy.text(none))
                    .font(isOnTape ? Tape.marker(22) : .body)
                    .foregroundStyle(label == nil ? (isOnTape ? Tape.print : Look.faintInk) : (isOnTape ? Tape.ink : Look.ink))
                    .multilineTextAlignment(.leading)
                Spacer(minLength: 8)
                Image(systemName: "chevron.forward").font(.caption.bold()).foregroundStyle(isOnTape ? Tape.pen : Look.accent)
            }
            Group { if isOnTape { row.frame(minHeight: 44) } else { row.inkField() } }
                .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .accessibilityLabel(Copy.text(title))
        .accessibilityValue(label ?? Copy.text(none))
        .sheet(isPresented: $isPicking) {
            LocationPicker(title: pickerTitle, none: none, placing: placing, selection: selection, picked: picked)
        }
    }
}
