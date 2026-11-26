import AVFoundation
import UIKit

enum MicrophonePermissionState {
  case undetermined
  case denied
  case granted
}

@MainActor
final class PermissionService: ObservableObject {

  @Published private(set) var microphoneState = MicrophonePermissionState.undetermined
  @Published private(set) var isKeyboardAdded = false
  @Published private(set) var hasFullAccess = false

  static func hasFullAccessSync() -> Bool {
    let settings = SharedSettings()
    settings.synchronize()
    return KeyboardRegistration.hasReportedFullAccess(
      containingAppBundleIdentifier: Bundle.main.bundleIdentifier,
      reportingKeyboardIdentifier: settings.keyboardFullAccessBundleID,
      granted: settings.hasFullAccess, observedAt: settings.keyboardFullAccessObservedAt,
      now: CFAbsoluteTimeGetCurrent())
  }

  static func isKeyboardAddedSync() -> Bool {
    let keyboards = UserDefaults.standard.stringArray(forKey: self.appleKeyboardsKey) ?? []
    if KeyboardRegistration.isAdded(in: keyboards, containingAppBundleIdentifier: Bundle.main.bundleIdentifier) {
      return true
    }
    let settings = SharedSettings()
    settings.synchronize()
    // AppleKeyboards is not always exposed to the containing app. Preserve
    // the same real-extension evidence as the ordinary Full Access check;
    // a one-minute timeout here otherwise makes completed setup regress.
    // Explicit verification still requires a new report after its own epoch.
    return KeyboardRegistration.hasReportedFullAccess(
      containingAppBundleIdentifier: Bundle.main.bundleIdentifier,
      reportingKeyboardIdentifier: settings.keyboardFullAccessBundleID,
      granted: settings.hasFullAccess,
      observedAt: settings.keyboardFullAccessObservedAt, now: CFAbsoluteTimeGetCurrent())
  }

  func refreshAll() {
    self.registerFullAccessObserverIfNeeded()
    self.refreshMicrophoneState()
    self.refreshKeyboardAdded()
    self.refreshFullAccess()
    TranscriptionBridge.postDarwinNotification(DarwinNotificationName.requestFullAccessStatus)
  }

  func refreshMicrophoneState() {
    let permission = AVAudioApplication.shared.recordPermission
    switch permission {
    case .granted:
      self.microphoneState = .granted
    case .denied:
      self.microphoneState = .denied
    case .undetermined:
      self.microphoneState = .undetermined
    @unknown default:
      self.microphoneState = .denied
    }
    self.settings.isMicrophoneAuthorized = self.microphoneState == .granted
  }

  func requestMicrophonePermission() {
    AVAudioApplication.requestRecordPermission { [weak self] granted in
      Task { @MainActor [weak self] in
        guard let self else { return }
        self.microphoneState = granted ? .granted : .denied
        self.settings.isMicrophoneAuthorized = granted
      }
    }
  }

  func refreshKeyboardAdded() {
    self.isKeyboardAdded = Self.isKeyboardAddedSync()
  }

  func refreshFullAccess() {
    self.settings.synchronize()
    if let startedAt = self.fullAccessVerificationStartedAt {
      self.hasFullAccess = KeyboardRegistration.hasVerifiedFullAccess(
        containingAppBundleIdentifier: Bundle.main.bundleIdentifier,
        reportingKeyboardIdentifier: self.settings.keyboardFullAccessBundleID,
        granted: self.settings.hasFullAccess, observedAt: self.settings.keyboardFullAccessObservedAt,
        verificationStartedAt: startedAt, now: CFAbsoluteTimeGetCurrent())
      if self.hasFullAccess { self.fullAccessVerificationStartedAt = nil }
    } else {
      self.hasFullAccess = Self.hasFullAccessSync()
    }
  }

  /// Call on the keyboard setup screen. A cached true from before this attempt
  /// cannot complete it; the real keyboard must report after this point.
  func beginFullAccessVerification() {
    self.registerFullAccessObserverIfNeeded()
    self.fullAccessVerificationStartedAt = CFAbsoluteTimeGetCurrent()
    self.hasFullAccess = false
    self.refreshKeyboardAdded()
    TranscriptionBridge.postDarwinNotification(DarwinNotificationName.requestFullAccessStatus)
  }

  func endFullAccessVerification() {
    self.fullAccessVerificationStartedAt = nil
  }

  private static let appleKeyboardsKey = "AppleKeyboards"

  private let settings = SharedSettings()
  private var fullAccessObserver: DarwinNotificationObserver?
  private var fullAccessVerificationStartedAt: TimeInterval?

  private func registerFullAccessObserverIfNeeded() {
    guard self.fullAccessObserver == nil else { return }
    self.fullAccessObserver = TranscriptionBridge.observeDarwinNotification(
      DarwinNotificationName.fullAccessChanged
    ) { [weak self] in
      DispatchQueue.main.async {
        self?.refreshKeyboardAdded()
        self?.refreshFullAccess()
      }
    }
  }
}
