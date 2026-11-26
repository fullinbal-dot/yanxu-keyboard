import Foundation

enum AppGroup {
  static let identifier = AppIdentity.appGroup

  static var containerURL: URL? {
    FileManager.default.containerURL(forSecurityApplicationGroupIdentifier: identifier)
  }

  static var sharedDefaults: UserDefaults? {
    UserDefaults(suiteName: identifier)
  }
}

enum DeepLink {
  static let scheme = AppIdentity.urlScheme
  static let dictateHost = "dictate"
  static let stopHost = "stop"
  static let settingsHost = "settings"
  static let modelsHost = "models"
  static let setupMicHost = "setup-mic"
  static let unlockHost = "unlock"

  static var dictateURL: URL? {
    URL(string: "\(scheme)://\(dictateHost)")
  }

  static var settingsURL: URL? {
    URL(string: "\(scheme)://\(settingsHost)")
  }

  static var modelsURL: URL? {
    URL(string: "\(scheme)://\(modelsHost)")
  }

  static var setupMicURL: URL? {
    URL(string: "\(scheme)://\(setupMicHost)")
  }

  static var unlockURL: URL? {
    URL(string: "\(scheme)://\(unlockHost)")
  }
}

enum SharedKey {
  static let transcribedText = "transcribedText"
  static let lastDictationOutcome = "lastDictationOutcome"
  static let isRecording = "isRecording"
  static let selectedVariant = "selectedVariant"
  static let keyboardRequestedDictation = "keyboardRequestedDictation"
  static let keyboardRequestedDictationAt = "keyboardRequestedDictationAt"
  static let keyboardHoldRequestID = "keyboardHoldRequestID"
  static let dictationStartedRequestID = "dictationStartedRequestID"
  static let dictationStoppedRequestID = "dictationStoppedRequestID"
  static let keyboardHoldIsPressed = "keyboardHoldIsPressed"
  static let keyboardHoldUpdatedAt = "keyboardHoldUpdatedAt"
  static let keyboardCancelledHoldRequestID = "keyboardCancelledHoldRequestID"
  static let keyboardFullAccessBundleID = "keyboardFullAccessBundleID"
  static let keyboardFullAccessObservedAt = "keyboardFullAccessObservedAt"
  static let retainDictationHistory = "retainDictationHistory"
  static let appLanguage = "appLanguage"
  static let retentionPolicy = "retentionPolicy"
  static let isSessionActive = "isSessionActive"
  static let mainAppHeartbeat = "mainAppHeartbeat"
  static let sessionAutoStopPolicy = "sessionAutoStopPolicy"
  static let whisperKitModelPath = "whisperKitModelPath"
  static let hostBundleId = "hostBundleId"
  static let canResolveHostApplication = "canResolveHostApplication"
  static let hostPid = "hostPid"
  static let hostPidVersion = "hostPidVersion"
  static let rememberedHostsByProcess = "rememberedHostsByProcess"
  static let downloadInProgressVariants = "downloadInProgressVariants"
  static let downloadStartedAt = "downloadStartedAt"
  static let preferredLanguagesPerVariant = "preferredLanguagesPerVariant"
  static let hasUsableModel = "hasUsableModel"
  static let parakeetV3NeedsRedownload = "parakeetV3NeedsRedownload"
  static let audioLevel = "audioLevel"
  static let isMicrophoneAuthorized = "isMicrophoneAuthorized"
  static let hasCompletedOnboarding = "hasCompletedOnboarding"
  static let onboardingRecord = "onboardingRecord"
  static let onboardingPracticePid = "onboardingPracticePid"
  static let onboardingPracticeAt = "onboardingPracticeAt"
  static let micHintDismissed = "micHintDismissed"
  static let hasFullAccess = "hasFullAccess"
  static let isModelLoading = "isModelLoading"
  static let hasPreparedModelOnce = "hasPreparedModelOnce"
  static let useCustomSpaceBar = "useCustomSpaceBar"
  static let isTranslationMode = "isTranslationMode"
  static let appWritingStyles = "appWritingStyles"
  static let defaultWritingStyle = "defaultWritingStyle"
  static let selectedLLMVariant = "selectedLLMVariant"
  static let hasUsableLLMModel = "hasUsableLLMModel"
  static let llmDownloadInProgressVariants = "llmDownloadInProgressVariants"
  static let completedLLMUpgradeFrom = "completedLLMUpgradeFrom"
  static let declinedLLMUpgrades = "declinedLLMUpgrades"
  static let isLLMProcessing = "isLLMProcessing"
  static let llmEnabled = "llmEnabled"
  static let defaultLLMAction = "defaultLLMAction"
  static let defaultLLMActionSelection = "defaultLLMActionSelection"
  static let llmCustomPrompts = "llmCustomPrompts"
  static let longPressLLMAction = "longPressLLMAction"
  static let disabledLLMActions = "disabledLLMActions"
  static let snippets = "snippets"
  static let dictationSessionToken = "dictationSessionToken"
  static let showGlobeKey = "showGlobeKey"
  static let needsInputModeSwitchKey = "needsInputModeSwitchKey"
  static let alsoCopyToClipboard = "alsoCopyToClipboard"
  static let keyboardKind = "keyboardKind"
  static let keyboardHapticsEnabled = "keyboardHapticsEnabled"
  static let periodShortcutEnabled = "periodShortcutEnabled"
  static let entitlementStatus = "entitlementStatus"
  static let entitlementEnvironment = "entitlementEnvironment"
  static let freeWordsUsed = "freeWordsUsed"
}

enum DarwinNotificationName {
  static let requestFullAccessStatus = "\(AppIdentity.bundleIDBase).requestFullAccessStatus"
  static let transcriptionReady = "\(AppIdentity.bundleIDBase).transcriptionReady"
  static let dictationStarted = "\(AppIdentity.bundleIDBase).dictationStarted"
  static let dictationStopped = "\(AppIdentity.bundleIDBase).dictationStopped"
  static let requestStartDictation = "\(AppIdentity.bundleIDBase).requestStartDictation"
  static let requestStopDictation = "\(AppIdentity.bundleIDBase).requestStopDictation"
  static let sessionStarted = "\(AppIdentity.bundleIDBase).sessionStarted"
  static let sessionEnded = "\(AppIdentity.bundleIDBase).sessionEnded"
  static let requestSessionStatus = "\(AppIdentity.bundleIDBase).requestSessionStatus"
  static let fullAccessChanged = "\(AppIdentity.bundleIDBase).fullAccessChanged"
  static let modelLoadingFailed = "\(AppIdentity.bundleIDBase).modelLoadingFailed"
  static let requestLLMProcessing = "\(AppIdentity.bundleIDBase).requestLLMProcessing"
  static let llmProcessingStarted = "\(AppIdentity.bundleIDBase).llmProcessingStarted"
  static let llmProcessingComplete = "\(AppIdentity.bundleIDBase).llmProcessingComplete"
  static let llmProcessingFailed = "\(AppIdentity.bundleIDBase).llmProcessingFailed"
  static let dictationLockChanged = "\(AppIdentity.bundleIDBase).dictationLockChanged"
  static let keyboardShownInPractice = "\(AppIdentity.bundleIDBase).keyboardShownInPractice"
}

enum SessionAutoStopPolicy: String, CaseIterable, Sendable {
  case never
  case fiveMinutes
  case fifteenMinutes
  case thirtyMinutes
  case oneHour
  case twoHours
  case fourHours
  case eightHours
  case twelveHours

  var displayNameKey: String {
    switch self {
    case .never: "Never"
    case .fiveMinutes: "5 minutes"
    case .fifteenMinutes: "15 minutes"
    case .thirtyMinutes: "30 minutes"
    case .oneHour: "1 hour"
    case .twoHours: "2 hours"
    case .fourHours: "4 hours"
    case .eightHours: "8 hours"
    case .twelveHours: "12 hours"
    }
  }

  var timeoutSeconds: TimeInterval? {
    switch self {
    case .never: nil
    case .fiveMinutes: 300
    case .fifteenMinutes: 900
    case .thirtyMinutes: 1_800
    case .oneHour: 3_600
    case .twoHours: 7_200
    case .fourHours: 14_400
    case .eightHours: 28_800
    case .twelveHours: 43_200
    }
  }
}

extension Notification.Name {
  static let appLanguageChangeRequested = Notification.Name("app.sayboard.appLanguageChangeRequested")
  static let dictationFailedNoModel = Notification.Name("app.sayboard.dictationFailedNoModel")
  static let dictationFailedNoMic = Notification.Name("app.sayboard.dictationFailedNoMic")
  static let purchaseScreenRequested = Notification.Name("app.sayboard.purchaseScreenRequested")
}

enum AppLanguageConfig {

  static let supported: Set = [
    "en",
    "ru",
    "bg",
    "cs",
    "da",
    "de",
    "el",
    "es",
    "et",
    "fi",
    "fr",
    "hi",
    "hr",
    "hu",
    "it",
    "ja",
    "ko",
    "lt",
    "lv",
    "nl",
    "no",
    "pl",
    "pt",
    "ro",
    "sk",
    "sl",
    "sv",
    "tr",
    "uk",
    "zh",
  ]
  static let fallback = "en"

  static func resolveLanguage(from preferredLanguages: [String]) -> String {
    let systemLanguage = preferredLanguages.first
      .flatMap { Locale(identifier: $0).language.languageCode?.identifier }
      ?? self.fallback
    let appLanguage = self.systemLanguageAliases[systemLanguage] ?? systemLanguage
    return self.supported.contains(appLanguage) ? appLanguage : self.fallback
  }

  private static let systemLanguageAliases = ["nb": "no", "nn": "no"]

}

enum AnimationSpeed {
  static let globalMultiplier: Float = 1.5
}
