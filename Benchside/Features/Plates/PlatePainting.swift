import SwiftUI

/// Pick a sample, then tap where it goes: one well, a whole row or a whole column.
struct PlatePainting: View {
    @Binding var sheet: PlateSheet
    /// Nil is the eraser.
    @State private var sample: PlateMap.Sample.ID?
    @State private var brush = PlateBrush.well
    @State private var isWhole = true
    @State private var before: [PlateMap] = []
    @State private var problem: PlateMap.Problem?

    var body: some View {
        VStack(alignment: .leading, spacing: 12) {
            ScrollView(.horizontal) {
                HStack(spacing: 10) {
                    ForEach(Array(sheet.map.samples.enumerated()), id: \.element.id) { index, item in
                        choice("\(index + 1). \(item.name)", item.id)
                    }
                    choice(Copy.text("plate.eraser"), nil)
                }
                .padding(3)
            }
            .scrollIndicators(.hidden)
            Picker(Copy.text("plate.brush"), selection: $brush) {
                ForEach(PlateBrush.allCases) { Text(Copy.text("plate.brush.\($0.rawValue)")).tag($0) }
            }
            .pickerStyle(.segmented)
            if let problem {
                Label(PlateText().problem(problem), systemImage: "exclamationmark.triangle.fill")
                    .font(.callout)
                    .symbolRenderingMode(.multicolor)
            }
            PlateGrid(map: sheet.map, showsProgress: false, isWhole: $isWhole, tapped: paint)
            // The buttons stay at the foot, where a thumb is.
            Spacer(minLength: 0)
            HStack(spacing: 10) {
                Button(Copy.text("plate.undo")) { if let last = before.popLast() { sheet.map = last } }
                    .buttonStyle(InkButtonStyle())
                    .disabled(before.isEmpty)
                    .opacity(before.isEmpty ? 0.5 : 1)
                PlateZoom(isWhole: $isWhole)
                Button { sheet.stage = .setup } label: { Text(Copy.text("plate.painted")).frame(maxWidth: .infinity) }
                    .buttonStyle(InkButtonStyle(isProminent: true))
            }
        }
        .padding(16)
        .dynamicTypeSize(...DynamicTypeSize.accessibility1)
        .buzzes(.selection, trigger: sheet.map.painted)
        .onAppear { sample = sheet.map.samples.first?.id }
    }

    private func choice(_ words: String, _ id: PlateMap.Sample.ID?) -> some View {
        Button { sample = id } label: { Text(words).lineLimit(1) }
            .buttonStyle(InkButtonStyle(isProminent: sample == id))
            .accessibilityAddTraits(sample == id ? .isSelected : [])
    }

    private func paint(_ well: Well) {
        var map = sheet.map
        let wells = brush.wells(at: well, on: map.shape)
        // A second tap with the same sample takes it off again.
        let isOn = wells.allSatisfy { map.painted[$0] == sample }
        do {
            try map.paint(wells, with: isOn ? nil : sample)
            problem = nil
        } catch {
            problem = error as? PlateMap.Problem
        }
        guard map != sheet.map else { return }
        before.append(sheet.map)
        sheet.map = map
    }
}
