import SwiftUI

/// The size, the samples and the order. All of it can be skipped, and then every well counts.
struct PlateSetup: View {
    @Binding var sheet: PlateSheet
    @Binding var offer: UndoOffer?
    let openMix: (UUID) -> Void

    @State private var newSamples = ""
    @State private var copies = 1
    @State private var problem: PlateMap.Problem?
    @State private var renaming: PlateMap.Sample?
    @State private var newName = ""
    @State private var isOwnSize = false
    @State private var volume: String
    @FocusState private var focus: Entry?
    private enum Entry { case name, volume, samples }
    private let text = PlateText()

    init(sheet: Binding<PlateSheet>, offer: Binding<UndoOffer?>, openMix: @escaping (UUID) -> Void) {
        _sheet = sheet
        _offer = offer
        self.openMix = openMix
        _volume = State(initialValue: Self.typed(sheet.wrappedValue.map.volume))
    }

    private static func typed(_ volume: Volume?) -> String { volume.map { NumberEntry.text($0.value(in: .microliters)) } ?? "" }

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 20) {
                VStack(alignment: .leading, spacing: 16) {
                    field("plate.name", $sheet.map.name, .name)
                    size
                    amount
                }
                .sketchCard()
                samples.sketchCard()
                if let problem {
                    Label(text.problem(problem), systemImage: "exclamationmark.triangle.fill")
                        .font(.headline)
                        .symbolRenderingMode(.multicolor)
                }
                order.sketchCard()
                if sheet.map.marks.isEmpty { PlateMixButton(map: sheet.map, open: openMix) }
                Button { go(to: .filling) } label: {
                    Text(Copy.text(sheet.map.marks.isEmpty ? "plate.start" : "plate.goOn")).frame(maxWidth: .infinity)
                }
                // Samples without wells come first. Until then this one steps back.
                .buttonStyle(InkButtonStyle(isProminent: sheet.map.unplaced.isEmpty))
                if sheet.map.painted.isEmpty {
                    Text(Copy.text("plate.everyWell")).font(.footnote).foregroundStyle(Look.faintInk)
                }
            }
            .padding(20)
        }
        .scrollDismissesKeyboard(.interactively)
        .toolbar {
            ToolbarItemGroup(placement: .keyboard) {
                Spacer()
                Button(Copy.text("calc.done")) { focus = nil }.fontWeight(.bold)
            }
        }
        .alert(Copy.text("plate.sample.rename"), isPresented: Binding(get: { renaming != nil }, set: { if !$0 { renaming = nil } })) {
            TextField(Copy.text("plate.sample"), text: $newName)
            Button(Copy.text("plate.save")) { if let renaming { sheet.map.rename(renaming.id, to: newName) } }
            Button(Copy.text("plate.cancel"), role: .cancel) {}
        }
    }

    private func go(to stage: PlateSheet.Stage) {
        focus = nil
        add()
        sheet.stage = stage
    }

    private func attempt(_ change: (inout PlateMap) throws -> Void) {
        do {
            try change(&sheet.map)
            problem = nil
        } catch {
            problem = error as? PlateMap.Problem
        }
    }

    // MARK: Volume

    private var amount: some View {
        VStack(alignment: .leading, spacing: 6) {
            field("plate.volume", $volume, .volume, spoken: "plate.volume.spoken").keyboardType(.decimalPad)
            // Never the old number next to one that does not read.
            if !volume.isBlank, sheet.map.volume == nil {
                Label(Copy.text("calc.unreadable", Copy.text("field.volumePerWell")), systemImage: "exclamationmark.triangle.fill")
                    .font(.callout)
                    .symbolRenderingMode(.multicolor)
            }
            if volume.isBlank { PlateMixVolume(map: sheet.map) { volume = Self.typed($0) } }
        }
        .onChange(of: volume) { sheet.map.volume = PlateSheet.volume(typed: volume) }
        // It can also change from outside, as when the ticks are cleared for the next reagent.
        .onChange(of: sheet.map.volume) { _, new in if new != PlateSheet.volume(typed: volume) { volume = Self.typed(new) } }
    }

    // MARK: Size

    private var size: some View {
        let shape = sheet.map.shape
        let isOwn = isOwnSize || PlateFormat(shape) == nil
        return VStack(alignment: .leading, spacing: 6) {
            Text(Copy.text("plate.size")).font(.headline).accessibilityHidden(true)
            Menu {
                ForEach(PlateFormat.allCases, id: \.self) { format in
                    Button(text.size(format.shape)) {
                        isOwnSize = false
                        attempt { try $0.resize(to: format.shape) }
                    }
                }
                Button(Copy.text("plate.size.choose")) { isOwnSize = true }
            } label: {
                MenuLabel(text: text.size(shape), fills: true)
            }
            .accessibilityLabel(Copy.text("plate.size"))
            .accessibilityValue(text.size(shape))
            if isOwn {
                Stepper(value: rows, in: GridShape.rowLimit) { Text(Copy.text("plate.rows", String(shape.rows))) }.frame(minHeight: 44)
                Stepper(value: columns, in: GridShape.columnLimit) { Text(Copy.text("plate.columns", String(shape.columns))) }.frame(minHeight: 44)
            }
        }
        .monospacedDigit()
    }

    private var rows: Binding<Int> {
        Binding(get: { sheet.map.shape.rows }, set: { new in
            attempt { try $0.resize(to: GridShape(rows: new, columns: $0.shape.columns)) }
        })
    }

    private var columns: Binding<Int> {
        Binding(get: { sheet.map.shape.columns }, set: { new in
            attempt { try $0.resize(to: GridShape(rows: $0.shape.rows, columns: new)) }
        })
    }

    // MARK: Samples

    private var samples: some View {
        VStack(alignment: .leading, spacing: 14) {
            VStack(alignment: .leading, spacing: 6) {
                field("plate.samples", $newSamples, .samples)
                Text(Copy.text("plate.samples.body")).font(.footnote).foregroundStyle(Look.faintInk)
            }
            Button(action: add) { Label(Copy.text("plate.samples.add"), systemImage: "plus").frame(maxWidth: .infinity) }
                .buttonStyle(InkButtonStyle())
                .disabled(newSamples.isBlank)
                .opacity(newSamples.isBlank ? 0.5 : 1)
            if sheet.map.samples.isEmpty, newSamples.isBlank {
                let map = $sheet.map
                PasteLink(job: .samples({ map.wrappedValue }) { map.wrappedValue = $0 }) { offer = $0 }
            }
            ForEach(Array(sheet.map.samples.enumerated()), id: \.element.id) { index, sample in row(index + 1, sample) }
            if !sheet.map.samples.isEmpty {
                Stepper(value: $copies, in: 1...24) { Text(Copy.text("plate.copies", String(copies))).monospacedDigit() }.frame(minHeight: 44)
                Button { attempt { try $0.layOut(copies: copies) } } label: {
                    Text(Copy.text("plate.layOut")).frame(maxWidth: .infinity)
                }
                .buttonStyle(InkButtonStyle(isProminent: !sheet.map.unplaced.isEmpty))
                Button { go(to: .painting) } label: {
                    Text(Copy.text("plate.paint")).frame(maxWidth: .infinity)
                }
                .buttonStyle(InkButtonStyle())
            }
        }
    }

    private func add() {
        guard !newSamples.isBlank else { return }
        sheet.map.addSamples(newSamples)
        newSamples = ""
    }

    private func row(_ number: Int, _ sample: PlateMap.Sample) -> some View {
        let wells = sheet.map.painted.count { $0.value == sample.id }
        return HStack(spacing: 12) {
            Text(String(number))
                .font(Look.number(.headline))
                .frame(width: 34, height: 34)
                .background(PlateCell.color(number), in: Circle())
                .overlay { Circle().stroke(Look.ink, lineWidth: 1.5) }
            VStack(alignment: .leading, spacing: 2) {
                Text(sample.name).font(.headline)
                Text(SessionText().count("plate.sample.wells", wells)).font(.footnote).foregroundStyle(Look.faintInk)
            }
            Spacer(minLength: 0)
            Menu {
                Button(Copy.text("plate.sample.rename"), systemImage: "pencil") { (newName, renaming) = (sample.name, sample) }
                Button(Copy.text("plate.sample.remove"), systemImage: "trash", role: .destructive) { remove(sample) }
            } label: {
                Image(systemName: "ellipsis").foregroundStyle(Look.faintInk).frame(minWidth: 44, minHeight: 44).contentShape(Rectangle())
            }
            .accessibilityLabel(Copy.text("plate.more", sample.name))
        }
        .monospacedDigit()
    }

    private func remove(_ sample: PlateMap.Sample) {
        let before = sheet.map
        attempt { try $0.remove(sample.id) }
        guard sheet.map != before else { return }
        let map = $sheet.map
        offer = UndoOffer(words: Copy.text("plate.deleted", sample.name)) { map.wrappedValue = before }
    }

    // MARK: Order

    private var order: some View {
        VStack(alignment: .leading, spacing: 12) {
            Text(Copy.text("plate.order")).font(.headline)
            Picker(Copy.text("plate.order"), selection: $sheet.map.direction) {
                ForEach(FillDirection.allCases, id: \.self) { Text(Copy.text("plate.order.\($0.rawValue)")).tag($0) }
            }
            .pickerStyle(.segmented)
            if !sheet.map.samples.isEmpty {
                Toggle(Copy.text("plate.bySample"), isOn: $sheet.map.isBySample).tint(Look.accent).frame(minHeight: 44)
            }
        }
    }

    private func field(_ key: String, _ typed: Binding<String>, _ entry: Entry, spoken: String? = nil) -> some View {
        VStack(alignment: .leading, spacing: 6) {
            Text(Copy.text(key)).font(.headline).accessibilityHidden(true)
            TextField("", text: typed)
                .font(.title3)
                .autocorrectionDisabled()
                .focused($focus, equals: entry)
                .submitLabel(.done)
                .onSubmit {
                    guard entry == .samples else { return }
                    add()
                    focus = .samples
                }
                .inkField(isFocused: focus == entry)
                .accessibilityLabel(Copy.text(spoken ?? key))
        }
    }
}
