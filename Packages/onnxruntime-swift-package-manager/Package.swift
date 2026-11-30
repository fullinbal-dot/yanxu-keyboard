// Yanxu compatibility bridge for the separately downloaded Microsoft ONNX Runtime 1.24.2.
// swift-tools-version: 6.0
import PackageDescription
import Foundation
let vendorMac = URL(fileURLWithPath: #filePath).deletingLastPathComponent().appendingPathComponent("Vendor/runtimes/osx-arm64/native").path
let package = Package(
    name: "onnxruntime-swift-package-manager",
    platforms: [.iOS(.v15), .macOS(.v14)],
    products: [
        .library(name: "onnxruntime", targets: ["OnnxRuntimeBindings", "onnxruntime_objc"]),
    ],
    targets: [
        .binaryTarget(name: "onnxruntime", path: "Vendor/ios/onnxruntime.xcframework"),
        .target(name: "CORTTrial", dependencies: [
            .target(name: "onnxruntime", condition: .when(platforms: [.iOS, .macCatalyst]))
        ], publicHeadersPath: "include",
           cxxSettings: [.headerSearchPath("../../Vendor/build/native/include")],
           linkerSettings: [
               .linkedLibrary("c++"),
               .unsafeFlags([vendorMac + "/libonnxruntime.1.24.2.dylib", "-Xlinker", "-rpath", "-Xlinker", vendorMac], .when(platforms: [.macOS])),
           ]),
        .target(name: "OnnxRuntimeBindings", dependencies: ["CORTTrial"]),
        .target(name: "onnxruntime_objc", dependencies: ["OnnxRuntimeBindings"]),
    ],
    cxxLanguageStandard: .cxx17
)
