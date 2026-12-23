import SwiftUI

/// The switches for the extras: one for each bundle, and one for each thing in a bundle that is on.
struct ExtrasPicker: View {
    private var extras: Extras { .shared }

    var body: some View {
        ForEach(ExtraBundle.allCases) { bundle in
            VStack(spacing: 18) {
                Toggle(isOn: Binding(get: { extras[bundle] }, set: { extras[bundle] = $0 })) {
                    VStack(alignment: .leading, spacing: 2) {
                        Text(Copy.text("extras.\(bundle.rawValue)")).font(Look.title(.headline))
                        Text(Copy.text("extras.\(bundle.rawValue).body")).font(.subheadline).foregroundStyle(Look.faintInk)
                    }
                }
                if extras[bundle] {
                    Look.ink.opacity(0.14).frame(height: 1.5).accessibilityHidden(true)
                    ForEach(bundle.extras) { extra in
                        Toggle(isOn: Binding(get: { extras[extra] }, set: { extras[extra] = $0 })) {
                            VStack(alignment: .leading, spacing: 2) {
                                Text(Copy.text("fun.\(extra.rawValue)"))
                                Text(Copy.text("fun.\(extra.rawValue).detail")).font(.subheadline).foregroundStyle(Look.faintInk)
                            }
                        }
                    }
                }
            }
            .tint(Look.accent)
            .sketchCard()
            .buzzes(.selection, trigger: extras[bundle])
        }
    }
}
