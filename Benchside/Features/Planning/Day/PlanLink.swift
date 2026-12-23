import SwiftUI

/// A card that opens a sheet.
struct PlanLink: View {
    let title: String
    let detail: String
    let open: () -> Void

    var body: some View {
        Button(action: open) {
            HStack {
                VStack(alignment: .leading, spacing: 2) {
                    Text(title).font(Look.title(.headline))
                    Text(detail).font(.subheadline).foregroundStyle(Look.faintInk)
                }
                .multilineTextAlignment(.leading)
                Spacer(minLength: 12)
                Image(systemName: "chevron.forward").foregroundStyle(Look.faintInk).accessibilityHidden(true)
            }
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .sketchCard()
    }
}
