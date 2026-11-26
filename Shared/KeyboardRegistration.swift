import Foundation

/// Registration and permission evidence must refer to this install's keyboard,
/// rather than a fixed upstream identifier or a previous app session's cache.
enum KeyboardRegistration {
  static let fullAccessObservationMaxAge: TimeInterval = 60

  static func keyboardIdentifier(containingAppBundleIdentifier identifier: String?) -> String? {
    guard let identifier, !identifier.isEmpty,
          identifier == identifier.trimmingCharacters(in: .whitespacesAndNewlines),
          !identifier.split(separator: ".", omittingEmptySubsequences: false).contains("") else {
      return nil
    }
    return identifier + ".keyboard"
  }

  static func isAdded(in registeredIdentifiers: [String], containingAppBundleIdentifier: String?) -> Bool {
    guard let expected = self.keyboardIdentifier(
      containingAppBundleIdentifier: containingAppBundleIdentifier
    ) else { return false }
    return registeredIdentifiers.contains(expected)
  }

  static func hasVerifiedFullAccess(
    containingAppBundleIdentifier: String?, reportingKeyboardIdentifier: String?, granted: Bool,
    observedAt: TimeInterval, verificationStartedAt: TimeInterval, now: TimeInterval
  ) -> Bool {
    guard self.hasReportedFullAccess(containingAppBundleIdentifier: containingAppBundleIdentifier,
      reportingKeyboardIdentifier: reportingKeyboardIdentifier, granted: granted,
      observedAt: observedAt, now: now),
          verificationStartedAt.isFinite, observedAt >= verificationStartedAt else { return false }
    return now - observedAt <= self.fullAccessObservationMaxAge
  }

  /// Last known evidence from the real extension. This is not a fresh probe;
  /// keep it separate so ordinary setup checks do not expire every minute.
  static func hasReportedFullAccess(
    containingAppBundleIdentifier: String?, reportingKeyboardIdentifier: String?, granted: Bool,
    observedAt: TimeInterval, now: TimeInterval
  ) -> Bool {
    granted && self.hasRecentKeyboardObservation(containingAppBundleIdentifier: containingAppBundleIdentifier,
      reportingKeyboardIdentifier: reportingKeyboardIdentifier, observedAt: observedAt, now: now,
      maximumAge: .greatestFiniteMagnitude)
  }

  /// A live report also proves the extension exists when AppleKeyboards has
  /// not reflected its registration yet. Old reports cannot serve as fallback.
  static func hasRecentKeyboardObservation(
    containingAppBundleIdentifier: String?, reportingKeyboardIdentifier: String?,
    observedAt: TimeInterval, now: TimeInterval,
    maximumAge: TimeInterval = fullAccessObservationMaxAge
  ) -> Bool {
    guard
          let expected = self.keyboardIdentifier(containingAppBundleIdentifier: containingAppBundleIdentifier),
          reportingKeyboardIdentifier == expected,
          observedAt.isFinite, now.isFinite, maximumAge.isFinite, maximumAge >= 0,
          observedAt > 0, observedAt <= now else { return false }
    return now - observedAt <= maximumAge
  }
}
