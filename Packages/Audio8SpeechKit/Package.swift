// swift-tools-version:6.0
// Based on the Apache-2.0 Audio8 SDK at 4b9f5164d917221dd28af4b858cd4feb02ca3607.
// Modified 2026-12-01: runtime-only targets and a local ONNX Runtime compatibility package.
import PackageDescription
let package = Package(
    name: "SpeechKit",
    platforms: [.macOS(.v15), .iOS(.v18)],
    products: [.library(name: "SpeechKit", targets: ["ASRKit"]),
               .library(name: "ASRKit", targets: ["ASRKit"])],
    dependencies: [.package(path: "../onnxruntime-swift-package-manager")],
    targets: [
        .target(name: "SpeechCore", dependencies: [
            .product(name: "onnxruntime", package: "onnxruntime-swift-package-manager")]),
        .target(name: "ASRKit", dependencies: ["SpeechCore"]),
    ]
)
