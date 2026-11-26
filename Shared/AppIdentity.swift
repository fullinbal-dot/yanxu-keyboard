import Foundation

/// The same build settings are expanded into all three targets' Info.plist files.
enum AppIdentity {
  static let bundleIDBase = Bundle.main.object(forInfoDictionaryKey: "LogosBundleIDBase") as? String
    ?? "com.example.logos"
  static let appGroup = Bundle.main.object(forInfoDictionaryKey: "LogosAppGroup") as? String
    ?? "group.com.example.logos.shared"
  static let urlScheme = Bundle.main.object(forInfoDictionaryKey: "LogosURLScheme") as? String
    ?? "com.example.logos"
  static var keyboardBundleIdentifier: String { self.bundleIDBase + ".keyboard" }
}
