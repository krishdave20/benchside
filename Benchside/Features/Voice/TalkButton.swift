import SwiftUI

extension EnvironmentValues {
    /// Opens the microphone for one exchange. Nil while the strip with its own microphone shows.
    @Entry var talk: (() -> Void)?
}

/// The microphone in the top bar of the other tabs.
struct TalkButton: View {
    @Environment(\.talk) private var talk

    var body: some View {
        if let talk {
            Button(action: talk) { Label(Copy.text("listen.talk"), systemImage: "mic") }
        }
    }
}
