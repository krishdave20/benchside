// swift-tools-version: 6.0
import PackageDescription

// ONNX Runtime 1.28.0 (MIT, Microsoft) behind four C functions. `fetch-runtime.sh` puts
// onnxruntime.xcframework next to this file. It is not in the repository, and nothing that
// depends on this package builds without it.
//
// Do not raise the version without reading fetch-runtime.sh: from 1.29 on, Microsoft's iOS
// builds send usage data over the network.
let package = Package(
    name: "SpeechRuntime",
    platforms: [.iOS(.v17)],
    products: [.library(name: "SpeechRuntime", targets: ["SpeechRuntime"])],
    targets: [
        .target(
            name: "SpeechRuntime",
            dependencies: ["onnxruntime"],
            linkerSettings: [.linkedLibrary("c++"), .linkedFramework("CoreML"), .linkedFramework("Foundation")]),
        .binaryTarget(name: "onnxruntime", path: "onnxruntime.xcframework"),
    ]
)
