import SwiftUI
import UIKit

/// The icon on the phone's home screen. Each one is Erlen as the app draws him, in something to wear or
/// with another liquid. The pictures are made by `Tools/AppIcons`.
enum AppIconChoice: String, CaseIterable, Identifiable {
    case classic, goggles, labCoat, partyHat, phenolRed, gfp

    var id: Self { self }

    /// The name in the asset catalog, and in the project's list of other icons. Nil is the usual one.
    var asset: String? { self == .classic ? nil : "Icon" + rawValue.prefix(1).uppercased() + rawValue.dropFirst() }

    var outfit: FlaskOutfit {
        switch self {
        case .goggles: .goggles
        case .labCoat: .labCoat
        case .partyHat: .partyHat
        case .classic, .phenolRed, .gfp: .none
        }
    }

    var liquid: FlaskLiquid {
        switch self {
        case .phenolRed: .phenolRed
        case .gfp: .gfp
        case .classic, .goggles, .labCoat, .partyHat: .copperSulfate
        }
    }

    static func named(_ asset: String?) -> AppIconChoice { allCases.first { $0.asset == asset } ?? .classic }
}

struct AppIconPicker: View {
    /// The phone remembers which one is in use, so the app does not.
    @State private var current = AppIconChoice.named(UIApplication.shared.alternateIconName)
    @State private var hasFailed = false

    var body: some View {
        VStack(alignment: .leading, spacing: 14) {
            LazyVGrid(columns: [GridItem(.adaptive(minimum: 96), spacing: 12, alignment: .top)], spacing: 18) {
                ForEach(AppIconChoice.allCases) { choice in
                    Button { use(choice) } label: { AppIconLabel(choice: choice, isChosen: choice == current) }
                        .accessibilityElement(children: .combine)
                        .accessibilityAddTraits(choice == current ? [.isButton, .isSelected] : .isButton)
                }
            }
            .buttonStyle(PressStyle())
            if hasFailed { Text(Copy.text("look.icon.failed")) }
        }
        .sketchCard()
        .buzzes(.selection, trigger: current)
    }

    private func use(_ choice: AppIconChoice) {
        guard choice != current else { return }
        Task {
            do {
                try await UIApplication.shared.setAlternateIconName(choice.asset)
                current = choice
                hasFailed = false
            } catch {
                hasFailed = true
            }
        }
    }
}

private struct AppIconLabel: View {
    let choice: AppIconChoice
    let isChosen: Bool

    var body: some View {
        VStack(spacing: 6) {
            Labware(kind: .flask, mood: .calm, isStill: true, outfit: choice.outfit, filling: choice.liquid)
                .padding(8)
                .frame(width: 76, height: 76)
                .background(Look.page, in: RoundedRectangle(cornerRadius: 17))
                .overlay { RoundedRectangle(cornerRadius: 17).stroke(Look.ink, lineWidth: isChosen ? 4 : 1.5) }
            HStack(spacing: 4) {
                if isChosen { Image(systemName: "checkmark").foregroundStyle(Look.accent).accessibilityHidden(true) }
                Text(Copy.text("look.icon.\(choice.rawValue)"))
            }
            .font(.system(.subheadline, design: .rounded, weight: .semibold))
            .multilineTextAlignment(.center)
        }
        .frame(maxWidth: .infinity)
        .contentShape(Rectangle())
    }
}
