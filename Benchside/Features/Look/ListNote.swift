import SwiftUI

/// What a list is for, at the top of it. While the list is empty, a drawing keeps the page from
/// looking broken.
struct ListNote: View {
    let words: String
    let labware: Labware.Kind
    let isEmpty: Bool

    var body: some View {
        VStack(spacing: 18) {
            if isEmpty { Labware(kind: labware, mood: .asleep).frame(height: 130).lands() }
            Text(words)
                .foregroundStyle(Look.faintInk)
                .multilineTextAlignment(isEmpty ? .center : .leading)
                .frame(maxWidth: .infinity, alignment: isEmpty ? .center : .leading)
        }
        .padding(.vertical, isEmpty ? 16 : 0)
    }
}
