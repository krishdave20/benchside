import SwiftUI

/// Light page, dark page, or whatever the phone does.
enum PageStyle: String, CaseIterable, Identifiable {
    var id: Self { self }
    case system, light, dark

    static let key = "page.style"

    /// Nil follows the phone.
    var colorScheme: ColorScheme? {
        switch self {
        case .system: nil
        case .light: .light
        case .dark: .dark
        }
    }
}

/// What is printed on the page behind every screen.
enum PaperStyle: String, CaseIterable, Identifiable {
    var id: Self { self }
    case grid, lined, dots

    static let key = "paperStyle"
}

/// What is in the flask. The colors are the same as on the website. Only the flask changes, never a
/// button or a warning.
enum FlaskLiquid: String, CaseIterable, Identifiable {
    var id: Self { self }
    case copperSulfate, phenolRed, gfp, lbBroth

    static let key = "flaskLiquid"

    var color: Color {
        switch self {
        case .copperSulfate: Look.liquid
        case .phenolRed: Look.pair(0xF0A3BD, 0xB8607F)
        case .gfp: Look.pair(0x9BD39A, 0x4F8F58)
        case .lbBroth: Look.pair(0xF2CF63, 0xB08A2C)
        }
    }
}

enum FlaskOutfit: String, CaseIterable, Identifiable {
    var id: Self { self }
    case none, goggles, partyHat, labCoat

    static let key = "flaskOutfit"
}
