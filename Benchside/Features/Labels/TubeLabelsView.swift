import SwiftUI

/// "Miniprep, 1 to 12" as a list to copy onto caps, one tap for each cap that is done.
struct TubeLabelsView: View {
    private struct PlateLink: Hashable { let id: UUID }

    private enum Entry { case name, first, last }

    // Kept, because phones lock while somebody is writing on caps.
    @AppStorage("labels.name") private var name = ""
    @AppStorage("labels.first") private var first = "1"
    @AppStorage("labels.last") private var last = ""
    @AppStorage("labels.done") private var done = 0
    @FocusState private var focus: Entry?
    @State private var opened: PlateLink?
    @Environment(ItemKeeper<PlateSheet>.self) private var plates

    private var labels: TubeLabels { TubeLabels(name: name, first: first, last: last) }

    var body: some View {
        List {
            VStack(alignment: .leading, spacing: 14) {
                if name.isBlank, last.isBlank { ListNote(words: Copy.text("labels.body"), labware: .tube, isEmpty: true) }
                field("labels.name", .name, $name)
                HStack(alignment: .bottom, spacing: 12) {
                    field("labels.first", .first, $first).keyboardType(.numberPad)
                    field("labels.last", .last, $last).keyboardType(.numberPad)
                }
            }
            .onPage()
            switch Result(catching: { try labels.labels() }) {
            case .success(let caps):
                if !caps.isEmpty { plate(caps).onPage() }
                rows(caps)
            case .failure(let error):
                if let problem = error as? TubeLabels.Problem {
                    Label(Copy.text("labels.problem.\(problem.rawValue)"), systemImage: "exclamationmark.triangle.fill")
                        .font(.headline)
                        .symbolRenderingMode(.multicolor)
                        .onPage()
                }
            }
        }
        .inkList()
        .navigationTitle(Copy.text("labels.title"))
        .navigationDestination(item: $opened) { PlatePage(id: $0.id) }
        .toolbar {
            ToolbarItemGroup(placement: .keyboard) {
                Spacer()
                Button(Copy.text("calc.done")) { focus = nil }.fontWeight(.bold)
            }
        }
        // Another list starts with no caps done.
        .onChange(of: labels) { done = 0 }
        .buzzes(.selection, trigger: done)
    }

    // MARK: On to the plate

    /// The same tubes on a plate, so nobody types them twice. How big it is stays the person's choice.
    @ViewBuilder private func plate(_ caps: [String]) -> some View {
        // The next thing to do once every cap is written.
        let style = InkButtonStyle(isProminent: done >= caps.count)
        if let made = plates.items.last(where: { $0.isWaiting(for: caps) }) {
            Button { opened = PlateLink(id: made.id) } label: { words("labels.plate.open") }.buttonStyle(style)
        } else {
            Menu {
                ForEach(PlateFormat.allCases.filter { $0.rawValue >= caps.count }, id: \.self) { format in
                    Button(PlateText().size(format.shape)) { layOut(caps, on: format.shape) }
                }
                if GridShape.rack.count >= caps.count { Button(Copy.text("plate.new.rack")) { layOut(caps, on: .rack) } }
            } label: {
                words("labels.plate")
            }
            .menuStyle(.button)
            .buttonStyle(style)
        }
    }

    private func words(_ key: String) -> some View { Text(Copy.text(key)).frame(maxWidth: .infinity) }

    private func layOut(_ caps: [String], on shape: GridShape) {
        focus = nil
        let new = PlateSheet(shape: shape, name: name, tubes: caps, written: done)
        plates.put(new)
        opened = PlateLink(id: new.id)
    }

    // MARK: Caps

    /// Caps are written in order, so a tap marks everything up to that one. A tap on the last one
    /// that is marked takes it back.
    private func rows(_ caps: [String]) -> some View {
        ForEach(Array(caps.enumerated()), id: \.offset) { index, cap in
            CapRow(cap: cap, isDone: index < done) { done = done == index + 1 ? index : index + 1 }
                .onSheet(row: index, of: caps.count, hasIcon: false)
        }
    }

    private func field(_ key: String, _ entry: Entry, _ typed: Binding<String>) -> some View {
        VStack(alignment: .leading, spacing: 6) {
            Text(Copy.text(key)).font(.headline).accessibilityHidden(true)
            TextField("", text: typed)
                .autocorrectionDisabled()
                .focused($focus, equals: entry)
                .inkField(isFocused: focus == entry)
                .accessibilityLabel(Copy.text(key))
        }
    }
}
