import SwiftUI

/// Small buttons of one width in straight columns, as many to a line as fit.
struct KeyGrid<Keys: View>: View {
    /// At the usual text size. It grows with the text.
    let narrowest: CGFloat
    @ViewBuilder let keys: Keys
    @ScaledMetric private var scale: CGFloat = 1

    var body: some View {
        LazyVGrid(columns: [GridItem(.adaptive(minimum: narrowest * scale), spacing: 10)], spacing: 10) { keys }
    }
}
