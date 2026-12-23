import SwiftUI
import UIKit

/// Draws the other app icons with the app's own drawing code. Run it with `make.sh`.
@main struct Icons {
    private static let icons: [(name: String, outfit: FlaskOutfit, liquid: FlaskLiquid)] = [
        ("IconGoggles", .goggles, .copperSulfate), ("IconLabCoat", .labCoat, .copperSulfate),
        ("IconPartyHat", .partyHat, .copperSulfate), ("IconPhenolRed", .none, .phenolRed), ("IconGfp", .none, .gfp),
    ]

    @MainActor static func main() throws {
        let folder = URL(fileURLWithPath: CommandLine.arguments[1])
        for icon in icons {
            let set = folder.appending(path: "\(icon.name).appiconset")
            try FileManager.default.createDirectory(at: set, withIntermediateDirectories: true)
            for scheme in [ColorScheme.light, .dark] {
                let picture = IconPicture(outfit: icon.outfit, liquid: icon.liquid).environment(\.colorScheme, scheme)
                let renderer = ImageRenderer(content: picture)
                // The App Store refuses an icon with see-through parts.
                renderer.isOpaque = true
                guard let image = renderer.uiImage?.pngData() else { throw CocoaError(.fileWriteUnknown) }
                try image.write(to: set.appending(path: scheme == .dark ? "icon-dark.png" : "icon-light.png"))
            }
            try Data(contents.utf8).write(to: set.appending(path: "Contents.json"))
        }
    }

    /// The same as for the usual icon.
    private static let contents = """
        {
          "images" : [
            { "filename" : "icon-light.png", "idiom" : "universal", "platform" : "ios", "size" : "1024x1024" },
            { "appearances" : [ { "appearance" : "luminosity", "value" : "dark" } ], "filename" : "icon-dark.png", "idiom" : "universal", "platform" : "ios", "size" : "1024x1024" }
          ],
          "info" : { "author" : "xcode", "version" : 1 }
        }

        """
}

private struct IconPicture: View {
    let outfit: FlaskOutfit
    let liquid: FlaskLiquid

    var body: some View {
        Canvas { context, size in
            context.fill(Path(CGRect(origin: .zero, size: size)), with: .color(Look.page))
            var grid = Path()
            for at in stride(from: 64.0, to: 1024, by: 128) {
                grid.move(to: CGPoint(x: at, y: 0)); grid.addLine(to: CGPoint(x: at, y: 1024))
                grid.move(to: CGPoint(x: 0, y: at)); grid.addLine(to: CGPoint(x: 1024, y: at))
            }
            context.stroke(grid, with: .color(Look.grid), lineWidth: 6)
        }
        .overlay {
            Labware(kind: .flask, mood: .calm, isStill: true, outfit: outfit, filling: liquid).frame(height: 850)
        }
        .frame(width: 1024, height: 1024)
    }
}
