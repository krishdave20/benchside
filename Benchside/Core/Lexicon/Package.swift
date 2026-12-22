// swift-tools-version: 6.0
import PackageDescription

let package = Package(
    name: "Lexicon",
    // macOS is listed so `swift test` runs on a Mac, and a Mac app comes later.
    platforms: [.iOS(.v17), .macOS(.v14)],
    products: [
        .library(name: "Lexicon", targets: ["Lexicon"])
    ],
    targets: [
        .target(name: "Lexicon"),
        .testTarget(name: "LexiconTests", dependencies: ["Lexicon"]),
    ]
)
