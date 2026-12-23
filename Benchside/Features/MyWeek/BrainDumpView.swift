import SwiftUI

/// One big page to pour everything into. What is typed is kept as it is typed, so closing the app
/// loses nothing.
struct BrainDumpView: View {
    @AppStorage(MyWeek.dumpDraftKey) private var draft = ""
    @FocusState private var isFocused: Bool
    @State private var sorting: LogEntry.ID?
    @Environment(MyWeek.self) private var week

    var body: some View {
        TextEditor(text: $draft)
            .font(.title2)
            .scrollContentBackground(.hidden)
            .focused($isFocused)
            .padding(12)
            .background(Look.card, in: SketchBox())
            .overlay(alignment: .topLeading) {
                if draft.isEmpty {
                    Text(Copy.text("week.dump.prompt"))
                        .font(.title2)
                        .foregroundStyle(Look.faintInk)
                        .padding(.horizontal, 17)
                        .padding(.vertical, 20)
                        .allowsHitTesting(false)
                        .accessibilityHidden(true)
                }
            }
            .overlay { SketchBox().stroke(Look.ink, lineWidth: Look.line) }
            .accessibilityLabel(Copy.text("week.dump"))
            .padding(16)
            .background { PageBackground() }
            .foregroundStyle(Look.ink)
            .safeAreaInset(edge: .bottom) {
                Button {
                    guard let id = week.brainDump(draft) else { return }
                    draft = ""
                    isFocused = false
                    sorting = id
                } label: { Text(Copy.text("week.dump.save")).frame(maxWidth: .infinity) }
                    .buttonStyle(InkButtonStyle(isProminent: true))
                    .environment(\.atBench, true)
                    .disabled(draft.isBlank)
                    .opacity(draft.isBlank ? 0.5 : 1)
                    .padding([.horizontal, .bottom], 16)
            }
            .navigationTitle(Copy.text("week.dump"))
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                if !week.dumps.isEmpty {
                    ToolbarItem(placement: .primaryAction) {
                        NavigationLink { DumpsView() } label: { Label(Copy.text("week.dumps"), systemImage: "clock.arrow.circlepath") }
                    }
                }
            }
            .navigationDestination(item: $sorting) { SortView(id: $0) }
    }
}

/// Earlier brain dumps, to read or go on sorting.
struct DumpsView: View {
    @Environment(MyWeek.self) private var week

    var body: some View {
        let dumps = week.dumps
        List {
            if dumps.isEmpty { Text(Copy.text("notes.none")).foregroundStyle(Look.faintInk).onPage() }
            ForEach(Array(dumps.enumerated()), id: \.element.id) { index, dump in
                NavigationLink { SortView(id: dump.id) } label: {
                    VStack(alignment: .leading, spacing: 4) {
                        Text(dump.note?.text ?? "").lineLimit(3)
                        Text(SessionText().moment(dump.at)).font(.footnote).foregroundStyle(Look.faintInk)
                    }
                    .frame(minHeight: 44)
                }
                .onSheet(row: index, of: dumps.count, hasIcon: false)
                .swipeActions {
                    Button(role: .destructive) { week.log.remove(dump.id) } label: {
                        Label(Copy.text("entry.delete"), systemImage: "trash")
                    }
                }
            }
        }
        .inkList()
        .undoBar()
        .navigationTitle(Copy.text("week.dumps"))
        .navigationBarTitleDisplayMode(.inline)
    }
}

/// Each line, and what it should become. Nothing is filed until somebody taps, and the words in the
/// dump stay as they were.
struct SortView: View {
    let id: LogEntry.ID
    @State private var suggestions: [String: LineKind] = [:]
    @State private var isEditing = false
    @Environment(MyWeek.self) private var week

    var body: some View {
        let text = week.log.entry(id)?.note?.text ?? ""
        let lines = BrainDump.lines(text)
        List {
            WeekNotice()
            Text(Copy.text("week.sort.about")).foregroundStyle(Look.faintInk).onPage()
            ForEach(Array(lines.enumerated()), id: \.element) { index, line in
                row(line).onSheet(row: index, of: lines.count, hasIcon: false)
            }
            if lines.count > 1 || lines.first != text {
                WeekTitle(Copy.text("week.sort.exact"))
                Text(text).textSelection(.enabled).onSheet()
            }
        }
        .inkList()
        .undoBar()
        .navigationTitle(Copy.text("week.sort"))
        .navigationBarTitleDisplayMode(.inline)
        .toolbar {
            ToolbarItem(placement: .primaryAction) {
                Button { isEditing = true } label: { Label(Copy.text("note.edit"), systemImage: "pencil") }
            }
        }
        .sheet(isPresented: $isEditing) { NoteSheet(editing: week.log.entry(id)) }
        .task(id: lines) { await suggest(lines) }
    }

    private func row(_ line: String) -> some View {
        let current = week.piece(of: id, line: line)?.note.map(LineKind.init)
        let suggested = current == nil ? suggestions[line] : nil
        return VStack(alignment: .leading, spacing: 10) {
            Text(line)
            if let suggested {
                Text(Copy.text("week.sort.suggested", Copy.text("week.kind.\(suggested.rawValue)"))).font(.footnote.weight(.semibold))
            }
            Wrap(spacing: 8, lineSpacing: 8, isCentered: false) {
                ForEach(LineKind.allCases, id: \.self) { kind in
                    Button { week.sort(line, of: id, as: current == kind ? nil : kind) } label: {
                        if current == kind {
                            Label(Copy.text("week.kind.\(kind.rawValue)"), systemImage: "checkmark")
                        } else {
                            Text(Copy.text("week.kind.\(kind.rawValue)"))
                        }
                    }
                    .buttonStyle(InkButtonStyle(isProminent: suggested == kind))
                    .accessibilityAddTraits(current == kind ? .isSelected : [])
                    .accessibilityHint(suggested == kind ? Copy.text("week.sort.hint") : "")
                }
            }
        }
        .accessibilityElement(children: .contain)
    }

    private func suggest(_ lines: [String]) async {
        guard let sorter = OnDeviceWriter.sorter() else { return }
        for line in lines where suggestions[line] == nil && week.piece(of: id, line: line) == nil {
            let kind = await sorter.suggest(line)
            guard !Task.isCancelled else { return }
            suggestions[line] = kind
        }
    }
}
