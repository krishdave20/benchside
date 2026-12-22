import SwiftUI

/// Stands in for the real first screen until there is a feature to show.
struct PlaceholderView: View {
    var body: some View {
        ContentUnavailableView(
            "benchside",
            systemImage: "waveform",
            description: Text("Nothing here yet.")
        )
    }
}

#Preview {
    PlaceholderView()
}
