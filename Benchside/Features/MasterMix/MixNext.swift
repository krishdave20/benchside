import SwiftUI

/// At the foot of the list: the next reagent and its volume on one big button, and a way back.
struct MixNext: View {
    @Binding var sheet: MixSheet
    let plan: MixSheet.Plan
    @Environment(\.staysStill) private var staysStill
    private let text = QuantityText()

    var body: some View {
        let next = sheet.next(in: plan)
        let canGoBack = !(sheet.taps ?? []).isEmpty
        // Nothing to do here once every tick is in, except to take the last one back.
        if next != nil || canGoBack {
            HStack(spacing: 10) {
                Button(action: back) {
                    Label(Copy.text("mix.back"), systemImage: "arrow.uturn.backward").frame(minHeight: 76)
                }
                .buttonStyle(InkButtonStyle())
                .disabled(!canGoBack)
                .opacity(canGoBack ? 1 : 0.5)
                if let next {
                    Button { mark(next) } label: {
                        VStack(spacing: 2) {
                            Text(Copy.text("mix.isIn", next.name)).font(.headline).lineLimit(2)
                            Text(volume(next)).font(Look.number(.title)).monospacedDigit()
                        }
                        .minimumScaleFactor(0.7)
                        .frame(maxWidth: .infinity, minHeight: 76)
                    }
                    .buttonStyle(InkButtonStyle(isProminent: true))
                    .accessibilityLabel(Copy.text("mix.isIn", "\(next.name), \(volume(next, spoken: true))"))
                } else {
                    Spacer(minLength: 0)
                }
            }
            .padding(.horizontal, 20)
            .padding(.vertical, 12)
            // The list above needs the room.
            .dynamicTypeSize(...DynamicTypeSize.accessibility1)
            .background(Look.page)
            .overlay(alignment: .top) { Rectangle().fill(Look.ink).frame(height: Look.line) }
            .animation(staysStill ? nil : .snappy, value: next)
        }
    }

    private func volume(_ row: MixSheet.Plan.Row, spoken: Bool = false) -> String {
        spoken
            ? text.spoken(.volume(row.volume), field: .componentVolume, precision: .result)
            : text.screen(.volume(row.volume), field: .componentVolume, precision: .result)
    }

    private func mark(_ row: MixSheet.Plan.Row) {
        sheet.toggle(row)
        // Said aloud with VoiceOver, because the button under the finger has just changed.
        let next = sheet.next(in: plan).map { Copy.text("mix.said.next", "\($0.name), \(volume($0, spoken: true))") }
        say([Copy.text("mix.said.in", row.name), next].compactMap(\.self).joined(separator: " "))
    }

    private func back() {
        guard let name = sheet.back() else { return }
        say(Copy.text("mix.said.back", name))
    }

    private func say(_ words: String) { AccessibilityNotification.Announcement(words).post() }
}
