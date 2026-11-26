// swift-tools-version: 6.0
import PackageDescription

// Exercises production Foundation code without waiting for the iOS SDK.
// Sources are symlinks to the app's files, not reimplementations.
let package = Package(
  name: "DictationValidation",
  platforms: [.macOS(.v13)],
  targets: [
    .target(name: "DictationCore"),
    .testTarget(name: "DictationCoreTests", dependencies: ["DictationCore"]),
  ]
)
