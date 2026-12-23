import SwiftUI

/// "Miniprep, 1 to 12" as a list to copy onto caps, one tap for each cap that is done.
struct TubeLabelsView: View {
    private enum Entry { case name, first, last }

    // Kept, because phones lock while somebody is writing on caps.
    @AppStorage("labels.name") private var name = ""
    @AppStorage("labels.first") private var first = "1"
    @AppStorage("labels.last") private var last = ""
    @AppStorage("labels.done") private var done = 0
    @FocusState private var focus: Entry?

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
            case .success(let caps): rows(caps)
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

    /// Caps are written in order, so a tap marks everything up to that one. A tap on the last one
    /// that is marked takes it back.
    private func rows(_ caps: [String]) -> some View {
        ForEach(Array(caps.enumerated()), id: \.offset) { index, cap in
            let isDone = index < done
            Button { done = done == index + 1 ? index : index + 1 } label: {
                HStack {
                    Text(cap)
                        .font(Look.number(.title2))
                        .monospacedDigit()
                        .strikethrough(isDone)
                        .foregroundStyle(isDone ? Look.faintInk : Look.ink)
                        .multilineTextAlignment(.leading)
                    Spacer(minLength: 8)
                    if isDone { Image(systemName: "checkmark").font(.headline) }
                }
                .frame(minHeight: 44)
                .contentShape(Rectangle())
            }
            .buttonStyle(.plain)
            .accessibilityAddTraits(isDone ? .isSelected : [])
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
