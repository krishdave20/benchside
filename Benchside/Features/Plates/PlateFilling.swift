import SwiftUI

/// Well by well at the bench. The next one is named large, and one big button marks it. Any well can
/// be tapped too, so this also answers "did I already add that?".
struct PlateFilling: View {
    @Binding var sheet: PlateSheet
    let writeDown: () -> Void
    @State private var isWhole = false
    @State private var line = Int.random(in: 1...3)
    @Environment(\.staysStill) private var staysStill
    @ScaledMetric(relativeTo: .largeTitle) private var large = 54

    init(sheet: Binding<PlateSheet>, writeDown: @escaping () -> Void) {
        _sheet = sheet
        self.writeDown = writeDown
    }

    var body: some View {
        let next = sheet.map.next
        VStack(spacing: 12) {
            header(next)
            PlateGrid(map: sheet.map, focus: next, isWhole: $isWhole) { mark($0) }
            // The buttons stay at the foot, where a thumb is.
            Spacer(minLength: 0)
            HStack(spacing: 10) {
                Button { undo() } label: {
                    Label(Copy.text("plate.undo"), systemImage: "arrow.uturn.backward").frame(minHeight: 88)
                }
                .buttonStyle(InkButtonStyle())
                .disabled(sheet.map.marks.isEmpty)
                .opacity(sheet.map.marks.isEmpty ? 0.5 : 1)
                if let next {
                    Button { mark(next) } label: {
                        Text(Copy.text("plate.isIn", next.name)).font(Look.number(.title)).frame(maxWidth: .infinity, minHeight: 88)
                    }
                    .buttonStyle(InkButtonStyle(isProminent: true))
                } else {
                    Button(action: writeDown) {
                        Text(Copy.text("plate.saw")).font(Look.number(.title3)).frame(maxWidth: .infinity, minHeight: 88)
                    }
                    .buttonStyle(InkButtonStyle(isProminent: true))
                }
            }
            HStack(spacing: 10) {
                Button { sheet.stage = .setup } label: { Text(Copy.text("plate.change")).frame(maxWidth: .infinity) }
                    .buttonStyle(InkButtonStyle())
                PlateZoom(isWhole: $isWhole)
            }
        }
        .padding(16)
        // The grid needs the room. The header is large at any setting.
        .dynamicTypeSize(...DynamicTypeSize.accessibility1)
        .animation(staysStill ? nil : .snappy, value: next)
        .buzzes(.selection, trigger: sheet.map.marks.count)
        .buzzes(.success, trigger: sheet.map.isDone) { _, isDone in isDone }
    }

    @ViewBuilder private func header(_ next: Well?) -> some View {
        if let next {
            VStack(spacing: 2) {
                Text(Copy.text("plate.next")).font(.subheadline.weight(.semibold)).foregroundStyle(Look.faintInk)
                HStack(alignment: .firstTextBaseline, spacing: 14) {
                    Text(next.name).font(.system(size: large, weight: .heavy, design: .rounded)).highlighted()
                    VStack(alignment: .leading, spacing: 0) {
                        if let sample = sheet.map.sample(in: next) { Text(sample.name).font(Look.title(.title2)).lineLimit(2) }
                        if let volume = sheet.map.volume {
                            Text(PlateText().volume(volume))
                                .font(Look.number(.title2))
                                .accessibilityLabel(PlateText().volume(volume, spoken: true))
                        }
                    }
                }
                .minimumScaleFactor(0.6)
                Text(PlateText().progress(sheet.map)).font(.subheadline)
            }
            .monospacedDigit()
            .frame(maxWidth: .infinity)
            .accessibilityElement(children: .combine)
        } else {
            VStack(spacing: 6) {
                HStack(spacing: 14) {
                    Labware(kind: .plate, mood: .happy).frame(width: 72, height: 72)
                    VStack(alignment: .leading, spacing: 4) {
                        Text(Copy.text("plate.done.\(line)")).font(Look.title(.headline))
                            // The plate gives up the room, or the line would be cut off.
                            .fixedSize(horizontal: false, vertical: true)
                        Text(PlateText().progress(sheet.map)).font(.subheadline).monospacedDigit()
                    }
                }
                .accessibilityElement(children: .combine)
                if let record = sheet.map.record { KeepLine(answer: LoggedCalculation(record), kept: $sheet.kept) }
            }
            .frame(maxWidth: .infinity)
        }
    }

    private func mark(_ well: Well) {
        guard sheet.tap(well) else { return }
        let map = sheet.map
        let isIn = map.filled.contains(well)
        let next = map.next.map { [$0.name, PlateText().contents(of: $0, map, spoken: true)].compactMap(\.self).joined(separator: ", ") }
        // Said aloud with VoiceOver, because the button under the finger has just changed.
        AccessibilityNotification.Announcement(
            [Copy.text(isIn ? "plate.said.in" : "plate.said.out", well.name), next.map { Copy.text("plate.said.next", $0) }]
                .compactMap(\.self).joined(separator: " ")
        ).post()
    }

    private func undo() {
        guard let well = sheet.back() else { return }
        AccessibilityNotification.Announcement(
            Copy.text(sheet.map.filled.contains(well) ? "plate.said.in" : "plate.said.out", well.name)).post()
    }
}
