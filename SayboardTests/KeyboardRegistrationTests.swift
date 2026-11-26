import Foundation
import Testing
#if canImport(DictationCore)
@testable import DictationCore
#else
@testable import Sayboard
#endif

@Suite("Keyboard identity and live permission evidence")
struct KeyboardRegistrationTests {
  private let appID = "com.example.logos"
  private let keyboardID = "com.example.logos.keyboard"

  @Test func personalBuildRecognizesItsEnabledKeyboard() {
    #expect(KeyboardRegistration.isAdded(
      in: ["en_US@sw=QWERTY;hw=Automatic", self.keyboardID],
      containingAppBundleIdentifier: self.appID))
  }

  @Test func upstreamOrSimilarlyNamedKeyboardCannotCompleteSetup() {
    #expect(!KeyboardRegistration.isAdded(
      in: ["app.sayboard.keyboard", self.keyboardID + ".old", self.appID],
      containingAppBundleIdentifier: self.appID))
    #expect(KeyboardRegistration.keyboardIdentifier(containingAppBundleIdentifier: "com.example.voice")
      == "com.example.voice.keyboard")
  }

  @Test func missingOrMalformedAppIdentityNeverFallsBackToUpstream() {
    for identifier: String? in [nil, "", "  ", "com.example.", ".example", "com..example", "com.example "] {
      #expect(!KeyboardRegistration.isAdded(in: ["app.sayboard.keyboard"],
        containingAppBundleIdentifier: identifier))
    }
  }

  @Test func actualCurrentKeyboardCanConfirmFullAccess() {
    #expect(self.verified(reportedID: self.keyboardID, granted: true, observedAt: 110))
  }

  @Test func cachedTrueFromBeforeVerificationOrAnotherKeyboardIsRejected() {
    #expect(!self.verified(reportedID: self.keyboardID, granted: true, observedAt: 99))
    #expect(!self.verified(reportedID: "app.sayboard.keyboard", granted: true, observedAt: 110))
    #expect(!self.verified(reportedID: nil, granted: true, observedAt: 110))
    #expect(!self.verified(reportedID: self.keyboardID, granted: false, observedAt: 110))
  }

  @Test func staleFutureAndInvalidObservationsCannotUnlockSetup() {
    #expect(!self.verified(reportedID: self.keyboardID, granted: true, observedAt: 110, now: 171))
    #expect(!self.verified(reportedID: self.keyboardID, granted: true, observedAt: 121))
    #expect(!self.verified(reportedID: self.keyboardID, granted: true, observedAt: .nan))
    #expect(!self.verified(reportedID: self.keyboardID, granted: true, observedAt: .infinity))
    #expect(!self.verified(reportedID: self.keyboardID, granted: true, observedAt: 0))
  }

  @Test func lastKnownPermissionDoesNotExpireAsFreshVerificationDoes() {
    #expect(KeyboardRegistration.hasReportedFullAccess(containingAppBundleIdentifier: self.appID,
      reportingKeyboardIdentifier: self.keyboardID, granted: true, observedAt: 110, now: 10_000))
    #expect(!self.verified(reportedID: self.keyboardID, granted: true, observedAt: 110, now: 10_000))
  }

  @Test func onlyRecentActualKeyboardCanReplaceMissingRegistrationArrayEntry() {
    #expect(KeyboardRegistration.hasRecentKeyboardObservation(containingAppBundleIdentifier: self.appID,
      reportingKeyboardIdentifier: self.keyboardID, observedAt: 110, now: 120))
    #expect(!KeyboardRegistration.hasRecentKeyboardObservation(containingAppBundleIdentifier: self.appID,
      reportingKeyboardIdentifier: self.keyboardID, observedAt: 110, now: 200))
    #expect(!KeyboardRegistration.hasRecentKeyboardObservation(containingAppBundleIdentifier: self.appID,
      reportingKeyboardIdentifier: "app.sayboard.keyboard", observedAt: 110, now: 120))
  }

  private func verified(reportedID: String?, granted: Bool, observedAt: TimeInterval,
                        now: TimeInterval = 120) -> Bool {
    KeyboardRegistration.hasVerifiedFullAccess(containingAppBundleIdentifier: self.appID,
      reportingKeyboardIdentifier: reportedID, granted: granted, observedAt: observedAt,
      verificationStartedAt: 100, now: now)
  }
}
