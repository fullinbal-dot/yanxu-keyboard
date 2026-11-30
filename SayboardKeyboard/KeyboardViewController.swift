
import ObjectiveC

import SwiftUI
import UIKit

final class KeyboardViewController: UIInputViewController {

  static var llmCompleteObserver: DarwinNotificationObserver?
  static var llmFailedObserver: DarwinNotificationObserver?
  static var llmStartedObserver: DarwinNotificationObserver?
  nonisolated(unsafe) static weak var activeInstance: KeyboardViewController?

  var llmOriginalText = ""
  var llmDocumentID: UUID?
  var isPerformingHistoryNavigation = false
  var pendingAutoActionText: String?
  var previousSpaceTap: PeriodShortcut.Tap?

  let keyboardState = KeyboardState()
  private var holdState = HoldToDictateState()
  var standaloneCapture: KeyboardMicrophoneCapture?
  var standaloneClient: StandaloneInferenceClient?
  var standaloneHolding = false
  var standaloneFinishing = false
  var dictationRequestID: UUID?
  var dictationDocumentID: UUID?

  var isCurrentDictationDocument: Bool {
    self.dictationDocumentID == self.textDocumentProxy.documentIdentifier
  }

  var canInsertCurrentDictation: Bool {
    guard let id = self.dictationRequestID, self.isCurrentDictationDocument else { return false }
    return SharedSettings().keyboardCancelledHoldRequestID != id.uuidString
  }

  func acknowledgeFinalDictationInsertion() {
    guard let id = self.dictationRequestID, self.isCurrentDictationDocument else { return }
    self.keyboardState.dictationCompletionGeneration &+= 1
    DiagnosticLog.write("dictation: inserted hold=\(id.uuidString)")
    TranscriptionBridge.postDarwinNotification(
      DarwinNotificationName.transcriptionReady + ".inserted." + id.uuidString)
  }

  var processingTimeoutTimer: Timer?
  var processingStartTime: Date?
  var receivedPingDuringProcessing = false

  override func loadView() {
    super.loadView()
    view.backgroundColor = .clear
    view.clipsToBounds = true

    if let inputView = view as? UIInputView {
      inputView.allowsSelfSizing = true
    }
  }

  override func updateViewConstraints() {
    super.updateViewConstraints()
    if self.heightConstraint == nil {
      for constraint in view.constraintsAffectingLayout(for: .vertical) {
        constraint.priority = .defaultHigh
      }
      let kind = self.keyboardState.keyboardKind
      let initialHeight = KeyboardMetrics.totalHeight(actionBarVisible: false, kind: kind)
      let hc = view.heightAnchor.constraint(equalToConstant: initialHeight)
      hc.priority = UILayoutPriority(rawValue: 999)
      hc.isActive = true
      self.heightConstraint = hc
    }
  }

  override func viewDidLoad() {
    super.viewDidLoad()
    self.hasDictationKey = true
    self.keyboardState.bootstrapLayoutSettings()
    Self.activeInstance = self
    self.setupFullAccessStatusObserver()
    self.keyboardState.onStaleLevelDetected = { [weak self] in
      guard let self else { return }
      self.resetProcessingState()
    }
  }

  override func viewWillAppear(_ animated: Bool) {
    super.viewWillAppear(animated)
    Self.activeInstance = self
    if self.hostingController == nil {
      self.setupKeyboardView()
    }
    self.keyboardState.refresh()
    self.keyboardState.isTranslationMode = SharedSettings().isTranslationMode
    self.updateKeyboardHeight(actionBarVisible: false)
    self.syncFullAccessIfChanged(force: true)
    self.prepareStandaloneDictation()
    self.keyboardState.appearedAt = CFAbsoluteTimeGetCurrent()
    saveHostBundleId()
    self.keyboardState.syncOnboardingPractice(hostProcessID: self.hostProcess?.pid)
    self.hasDeferredAppearanceInsert = false
  }

  override func viewWillDisappear(_ animated: Bool) {
    super.viewWillDisappear(animated)
    self.cancelStandaloneDictation()
    self.standaloneCapture?.deactivate()
    self.standaloneClient?.release()
    self.endHold(cancelled: true)
    self.cancelAutomaticCleanupForDocumentChange()
    self.invalidateHoldRequest()
    self.dictationDocumentID = nil
    self.keyboardState.clearLLMHistory()
    if !self.keyboardState.isRecording, !self.keyboardState.isProcessing {
      self.keyboardState.stopLevelPolling()
    }
  }

  private func cancelIfDictationDocumentChanged() {
    if self.dictationDocumentID != nil, !self.isCurrentDictationDocument {
      self.cancelStandaloneDictation()
      self.cancelAutomaticCleanupForDocumentChange()
      self.invalidateHoldRequest()
      self.dictationDocumentID = nil
      self.keyboardState.clearLLMHistory()
    }
  }

  func insertTranscribedText() {
    let response = TranscriptionBridge.readResponse()
    if let response {
      guard let id = self.dictationRequestID,
            response.requestID == id.uuidString,
            SharedSettings().keyboardCancelledHoldRequestID != id.uuidString,
            self.isCurrentDictationDocument else {
        TranscriptionBridge.clearTranscription()
        return
      }
    }
    let text = response?.text
    let _ = text?.isEmpty ?? true
    guard let text, !text.isEmpty else {
      DiagnosticLog.write("keyboard: NO TEXT available to insert")
      let settings = SharedSettings()
      settings.synchronize()
      if let outcome = settings.lastDictationOutcome {
        self.keyboardState.dictationOutcome = outcome
      }
      return
    }
    self.keyboardState.dictationOutcome = nil
    if !self.isPerformingHistoryNavigation {
      self.keyboardState.clearLLMHistory()
    }
    TranscriptionBridge.clearTranscription()

    if self.autoApplyLLMIfNeeded(directText: text) {
      return
    }

    DiagnosticLog.write("keyboard: inserting \(text.count) chars into textDocumentProxy")
    self.insertSpacedText(text)
    self.copyFinalTextToClipboardIfEnabled(text)
  }

  func copyFinalTextToClipboardIfEnabled(_ text: String) {
    guard SharedSettings().alsoCopyToClipboard else { return }
    UIPasteboard.general.string = text
  }

  func pingMainAppForSessionStatus() {
    TranscriptionBridge.postDarwinNotification(DarwinNotificationName.requestSessionStatus)
  }

  private static let staleFallbackTimeout: TimeInterval = 5
  private static let heartbeatStaleThreshold: TimeInterval = 1.5

  private static var transcriptionObserver: DarwinNotificationObserver?
  private static var dictationStartedObserver: DarwinNotificationObserver?
  private static var dictationStoppedObserver: DarwinNotificationObserver?
  private static var sessionStartedObserver: DarwinNotificationObserver?
  private static var sessionEndedObserver: DarwinNotificationObserver?
  private static var modelLoadingFailedObserver: DarwinNotificationObserver?
  private static var fullAccessStatusObserver: DarwinNotificationObserver?

  private var heightConstraint: NSLayoutConstraint?
  private var hostingHeightConstraint: NSLayoutConstraint?
  private var actionBarVisible = false
  private var statusStripHeight: CGFloat = 0

  private var hostingController: UIHostingController<KeyboardView>?
  private var staleFallbackTimer: Timer?
  private var lastSyncedFullAccess = false
  private var hasPerformedInitialFullAccessSync = false
  private var hasDeferredAppearanceInsert = false
  private let pingValidator = PingValidator()

  private func syncFullAccessIfChanged(force: Bool = false) {
    let current = self.hasFullAccess
    self.keyboardState.hasFullAccess = current
    guard force || !self.hasPerformedInitialFullAccessSync || current != self.lastSyncedFullAccess else { return }
    self.hasPerformedInitialFullAccessSync = true
    self.lastSyncedFullAccess = current
    let settings = SharedSettings()
    settings.hasFullAccess = current
    settings.keyboardFullAccessBundleID = Bundle.main.bundleIdentifier
    settings.keyboardFullAccessObservedAt = CFAbsoluteTimeGetCurrent()
    settings.synchronize()
    TranscriptionBridge.postDarwinNotification(DarwinNotificationName.fullAccessChanged)
  }

  private func setupFullAccessStatusObserver() {
    Self.fullAccessStatusObserver?.stopObserving()
    Self.fullAccessStatusObserver = TranscriptionBridge.observeDarwinNotification(
      DarwinNotificationName.requestFullAccessStatus
    ) {
      DispatchQueue.main.async {
        Self.activeInstance?.syncFullAccessIfChanged(force: true)
      }
    }
  }

  private func setupTranscriptionObserver() {
    Self.transcriptionObserver?.stopObserving()
    Self.transcriptionObserver = TranscriptionBridge.observeDarwinNotification(
      DarwinNotificationName.transcriptionReady
    ) {
      DispatchQueue.main.async {
        guard let vc = Self.activeInstance else {
          return
        }
        guard let requestID = TranscriptionBridge.readResponse()?.requestID,
              requestID == vc.dictationRequestID?.uuidString,
              vc.isCurrentDictationDocument else { return }
        let _ = vc.keyboardState.isRecording
        let _ = vc.keyboardState.isProcessing
        vc.cancelProcessingTimeout()
        vc.keyboardState.syncDictationLock()
        vc.insertTranscribedText()
        vc.finalizeProcessingPipeline()
      }
    }
  }

  private func setupForegroundObserver() {
    NotificationCenter.default.addObserver(
      self,
      selector: #selector(self.hostDidEnterForeground),
      name: UIApplication.willEnterForegroundNotification,
      object: nil,
    )
  }

  @objc
  private func hostDidEnterForeground() {
    self.syncFullAccessIfChanged()
    self.keyboardState.refresh()
    self.keyboardState.syncOnboardingPractice(hostProcessID: self.hostProcess?.pid)
    self.pingMainAppForSessionStatus()
    self.pingValidator.startIfNeeded(for: self.keyboardState)
    self.keyboardState.appearedAt = CFAbsoluteTimeGetCurrent()
    self.insertTranscribedText()
    self.checkForPendingLLMResult()
  }

  private func setupSessionObservers() {
    Self.dictationStartedObserver?.stopObserving()
    Self.dictationStoppedObserver?.stopObserving()
    Self.dictationStartedObserver = TranscriptionBridge.observeDarwinNotification(
      DarwinNotificationName.dictationStarted
    ) {
      DispatchQueue.main.async {
        guard let vc = Self.activeInstance else {
          return
        }
        let holdSettings = SharedSettings()
        if let id = holdSettings.dictationStartedRequestID.flatMap(UUID.init(uuidString:)) {
          guard id == vc.holdState.currentID else { return }
          let effect = vc.holdState.recorderStarted(id: id)
          if !holdSettings.isKeyboardHoldActive() || effect != nil {
            TranscriptionBridge.postDarwinNotification(DarwinNotificationName.requestStopDictation)
            return
          }
        } else {
          return
        }
        vc.staleFallbackTimer?.invalidate()
        vc.staleFallbackTimer = nil
        vc.pingValidator.cancel()
        vc.cancelProcessingTimeout()
        vc.keyboardState.isProcessing = false
        vc.keyboardState.isRecording = true
        if !vc.isPerformingHistoryNavigation {
          vc.keyboardState.clearLLMHistory()
        }
        vc.keyboardState.isSessionActive = true
        vc.keyboardState.startLevelPolling()
      }
    }

    Self.dictationStoppedObserver = TranscriptionBridge.observeDarwinNotification(
      DarwinNotificationName.dictationStopped
    ) {
      DispatchQueue.main.async {
        guard let vc = Self.activeInstance else {
          return
        }
        let settings = SharedSettings()
        if let id = settings.dictationStoppedRequestID.flatMap(UUID.init(uuidString:)) {
          guard id == vc.holdState.currentID else { return }
          vc.holdState.complete(id: id)
        } else if vc.holdState.currentID != nil {
          return
        }
        vc.cancelProcessingTimeout()
        vc.keyboardState.stopLevelPolling()
        vc.keyboardState.isRecording = false
        vc.keyboardState.syncModelLoading()
        vc.keyboardState.syncDictationLock()
        vc.insertTranscribedText()
        vc.finalizeProcessingPipeline()
      }
    }

    self.setupSessionLifecycleObservers()
    self.setupModelLoadingObservers()
  }

  private func finalizeProcessingPipeline() {
    self.keyboardState.isProcessing = false
    if self.keyboardState.isLLMProcessing {
      self.startProcessingTimeout()
    }
  }

  private func deleteAllText() {
    while textDocumentProxy.hasText {
      textDocumentProxy.deleteBackward()
    }
    if !self.isPerformingHistoryNavigation {
      self.keyboardState.clearLLMHistory()
    }
  }

  private func startDictationViaDarwin() {
    let processing = self.keyboardState.isProcessing
    let recording = self.keyboardState.isRecording
    let _ = self.keyboardState.isSessionActive

    guard !processing, !recording, !self.keyboardState.isLLMProcessing else {
      return
    }
    guard case .start(let id) = self.holdState.begin() else { return }
    self.keyboardState.clearLLMHistory()
    self.dictationRequestID = id
    self.dictationDocumentID = self.textDocumentProxy.documentIdentifier
    saveHostBundleId()
    let settings = SharedSettings()
    settings.synchronize()
    settings.keyboardHoldRequestID = id.uuidString
    settings.keyboardHoldIsPressed = true
    settings.keyboardHoldUpdatedAt = CFAbsoluteTimeGetCurrent()
    settings.keyboardCancelledHoldRequestID = nil
    settings.synchronize()

    let heartbeatAge = CFAbsoluteTimeGetCurrent() - settings.mainAppHeartbeat
    if !self.keyboardState.isSessionActive || heartbeatAge > Self.heartbeatStaleThreshold {
      self.openDictateDeepLinkFallback(reason: "heartbeat stale (\(heartbeatAge)s)")
      return
    }

    settings.dictationSessionToken = id.uuidString
    settings.synchronize()
    TranscriptionBridge.postDarwinNotification(DarwinNotificationName.requestStartDictation)

    self.staleFallbackTimer?.invalidate()
    self.staleFallbackTimer = Timer.scheduledTimer(
      withTimeInterval: Self.staleFallbackTimeout,
      repeats: false,
    ) { [weak self] _ in
      DispatchQueue.main.async {
        guard let self else { return }
        guard SharedSettings().isKeyboardHoldActive() else { return }
        let sessionActive = self.keyboardState.isSessionActive
        let isRec = self.keyboardState.isRecording
        self.openDictateDeepLinkFallback(
          reason: "stale fallback fired (no response in \(Self.staleFallbackTimeout)s, session=\(sessionActive) rec=\(isRec))"
        )
      }
    }
  }

  private func openDictateDeepLinkFallback(reason _: String) {
    let settings = SharedSettings()
    // A touch cannot survive switching apps. Prepare the recording session,
    // then require a fresh press back in the editor rather than latch the mic on.
    self.endHold(cancelled: true)
    if let id = settings.keyboardHoldRequestID.flatMap(UUID.init(uuidString:)) {
      self.holdState.complete(id: id)
    }
    settings.isSessionActive = false
    settings.lastDictationOutcome = .sessionPrepared
    self.keyboardState.dictationOutcome = .sessionPrepared
    settings.keyboardRequestedDictationAt = CFAbsoluteTimeGetCurrent()
    settings.keyboardRequestedDictation = true
    settings.dictationSessionToken = UUID().uuidString
    settings.synchronize()
    self.keyboardState.isSessionActive = false
    self.keyboardState.isProcessing = false
    guard let url = URL(string: "\(DeepLink.scheme)://prepare-session") else { return }
    if let openAction = self.keyboardState.openURLAction {
      openAction(url)
    } else {
      self.openURL(url)
    }
  }

  private func endHold(cancelled: Bool) {
    guard let effect = self.holdState.release(cancelled: cancelled) else { return }
    if case .stop(let id) = effect {
      DiagnosticLog.write("dictation: released hold=\(id.uuidString)")
    }
    let settings = SharedSettings()
    settings.keyboardHoldIsPressed = false
    settings.keyboardRequestedDictation = false
    if case .cancel(let id) = effect { settings.keyboardCancelledHoldRequestID = id.uuidString }
    settings.synchronize()
    self.staleFallbackTimer?.invalidate()
    self.staleFallbackTimer = nil
    TranscriptionBridge.postDarwinNotification(DarwinNotificationName.requestStopDictation)
    self.keyboardState.isProcessing = true
    self.keyboardState.stopLevelPolling()
    self.startProcessingTimeout()
  }

  /// Invalidates only this keyboard request; preserves the document ID so an
  /// explicit cleanup Retry can work after a timeout in the same editor.
  func invalidateHoldRequest() {
    let id = self.holdState.currentID ?? self.dictationRequestID
    if let id {
      let settings = SharedSettings()
      settings.keyboardCancelledHoldRequestID = id.uuidString
      settings.keyboardHoldIsPressed = false
      settings.synchronize()
      self.holdState.complete(id: id)
      TranscriptionBridge.postDarwinNotification(DarwinNotificationName.requestStopDictation)
    }
    self.dictationRequestID = nil
    self.keyboardState.isRecording = false
    self.keyboardState.isProcessing = false
    self.keyboardState.stopLevelPolling()
    self.cancelProcessingTimeout()
    self.staleFallbackTimer?.invalidate()
    self.staleFallbackTimer = nil
  }

}

extension KeyboardViewController {

  func stopDictationViaDarwin() {
    self.endHold(cancelled: false)
  }

  func cancelHoldDictation() {
    self.endHold(cancelled: true)
  }

  private func setupSessionLifecycleObservers() {
    Self.sessionStartedObserver?.stopObserving()
    Self.sessionEndedObserver?.stopObserving()
    Self.sessionStartedObserver = TranscriptionBridge.observeDarwinNotification(
      DarwinNotificationName.sessionStarted
    ) {
      DispatchQueue.main.async {
        guard let vc = Self.activeInstance else { return }
        let _ = vc.keyboardState.isSessionActive
        let isProc = vc.keyboardState.isProcessing
        vc.pingValidator.cancel()
        vc.keyboardState.isSessionActive = true
        if isProc || vc.keyboardState.isLLMProcessing {
          vc.receivedPingDuringProcessing = true
        } else {
          vc.cancelProcessingTimeout()
        }
      }
    }

    Self.sessionEndedObserver = TranscriptionBridge.observeDarwinNotification(
      DarwinNotificationName.sessionEnded
    ) {
      DispatchQueue.main.async {
        guard let vc = Self.activeInstance else { return }
        let _ = vc.keyboardState.isSessionActive
        if vc.keyboardState.isLLMProcessing {
          vc.failPendingLLMProcessing(.backgroundExpired)
        } else if vc.keyboardState.isProcessing {
          vc.startProcessingTimeout()
        } else {
          vc.invalidateHoldRequest()
        }
        vc.keyboardState.stopLevelPolling()
        vc.keyboardState.isSessionActive = false
        vc.keyboardState.isRecording = false
      }
    }
  }

  private func setupModelLoadingObservers() {
    Self.modelLoadingFailedObserver?.stopObserving()
    Self.modelLoadingFailedObserver = TranscriptionBridge.observeDarwinNotification(
      DarwinNotificationName.modelLoadingFailed
    ) {
      DispatchQueue.main.async {
        guard let vc = Self.activeInstance else { return }
        vc.resetProcessingState()
      }
    }
  }
}

extension KeyboardViewController {

  func updateKeyboardHeight(actionBarVisible: Bool) {
    self.actionBarVisible = actionBarVisible
    self.applyKeyboardHeight()
  }

  func updateStatusStripHeight(_ height: CGFloat) {
    let rounded = height.rounded(.up)
    guard self.statusStripHeight != rounded else { return }
    self.statusStripHeight = rounded
    self.applyKeyboardHeight()
  }

  func setupKeyboardView() {
    let proxy = self.makeKeyboardProxy()
    let keyboardView = KeyboardView(proxy: proxy, keyboardState: self.keyboardState)
    let hosting = UIHostingController(rootView: keyboardView)
    hosting.safeAreaRegions = []
    hosting.view.backgroundColor = .clear
    hosting.view.translatesAutoresizingMaskIntoConstraints = false

    self.addChild(hosting)
    self.view.addSubview(hosting.view)
    hosting.didMove(toParent: self)

    let kind = self.keyboardState.keyboardKind
    let initialHeight = KeyboardMetrics.totalHeight(actionBarVisible: false, kind: kind)
    let hostingHeight = hosting.view.heightAnchor.constraint(equalToConstant: initialHeight)
    NSLayoutConstraint.activate([
      hosting.view.leadingAnchor.constraint(equalTo: self.view.leadingAnchor),
      hosting.view.trailingAnchor.constraint(equalTo: self.view.trailingAnchor),
      hosting.view.bottomAnchor.constraint(equalTo: self.view.bottomAnchor),
      hostingHeight,
    ])
    self.hostingHeightConstraint = hostingHeight

    self.hostingController = hosting
  }

  private func applyKeyboardHeight() {
    guard let hc = self.heightConstraint else { return }
    let base = KeyboardMetrics.totalHeight(
      actionBarVisible: self.actionBarVisible,
      kind: self.keyboardState.keyboardKind,
    )
    let target = base + self.statusStripHeight
    guard hc.constant != target else { return }
    hc.constant = target
    self.hostingHeightConstraint?.constant = target
    UIView.performWithoutAnimation {
      self.view.layoutIfNeeded()
      self.view.superview?.layoutIfNeeded()
    }
  }

  private func makeKeyboardProxy() -> KeyboardProxy {
    KeyboardProxy(
      insertText: { [weak self] text in
        self?.previousSpaceTap = nil
        self?.textDocumentProxy.insertText(text)
      },
      insertSpace: { [weak self] in
        self?.insertSpace()
      },
      deleteBackward: { [weak self] in
        self?.previousSpaceTap = nil
        self?.textDocumentProxy.deleteBackward()
      },
      deleteAll: { [weak self] in
        self?.previousSpaceTap = nil
        self?.deleteAllText()
      },
      advanceToNextInputMode: { [weak self] in
        self?.advanceToNextInputMode()
      },
      openURL: { [weak self] url in
        self?.openURL(url)
      },
      startDictation: { [weak self] in
        self?.startStandaloneDictation()
      },
      stopDictation: { [weak self] in
        self?.stopStandaloneDictation()
      },
      cancelDictation: { [weak self] in self?.cancelStandaloneDictation() },
      toggleDictation: { [weak self] in
        guard let self else { return }
        if self.standaloneHolding { self.stopStandaloneDictation() }
        else { self.startStandaloneDictation() }
      },
      resolveHost: { [weak self] in
        self?.saveHostBundleId()
      },
      requestLLMProcessing: { [weak self] action, customPromptId in
        self?.requestLLMProcessing(action: action, customPromptId: customPromptId)
      },
      adjustTextPosition: { [weak self] offset in
        self?.previousSpaceTap = nil
        self?.textDocumentProxy.adjustTextPosition(byCharacterOffset: offset)
      },
      undoLLM: { [weak self] in self?.undoLLM() },
      redoLLM: { [weak self] in self?.redoLLM() },
      setActionBarVisible: { [weak self] visible in
        self?.updateKeyboardHeight(actionBarVisible: visible)
      },
      setStatusStripHeight: { [weak self] height in
        self?.updateStatusStripHeight(height)
      },
    )
  }
}

extension KeyboardViewController {

  private static var dictationLockObserver: DarwinNotificationObserver?

  private func setupDictationLockObserver() {
    Self.dictationLockObserver?.stopObserving()
    Self.dictationLockObserver = TranscriptionBridge.observeDarwinNotification(
      DarwinNotificationName.dictationLockChanged
    ) {
      DispatchQueue.main.async {
        guard let vc = Self.activeInstance else { return }
        vc.keyboardState.syncDictationLock()
        guard vc.keyboardState.isDictationLocked, vc.staleFallbackTimer?.isValid == true else { return }
        vc.staleFallbackTimer?.invalidate()
        vc.staleFallbackTimer = nil
        vc.openUnlockLink()
      }
    }
  }

  private func openUnlockLink() {
    guard let url = DeepLink.unlockURL else { return }
    if let openAction = self.keyboardState.openURLAction {
      openAction(url)
    } else {
      self.openURL(url)
    }
  }
}

extension KeyboardViewController {

  override func textDidChange(_ textInput: (any UITextInput)?) {
    super.textDidChange(textInput)
    self.cancelIfDictationDocumentChanged()
    self.syncInputModeSwitchKey()
    self.insertDeferredAppearanceText()
  }

  override func viewDidAppear(_ animated: Bool) {
    super.viewDidAppear(animated)
    self.insertDeferredAppearanceText()
  }

  private func syncInputModeSwitchKey() {
    let needsKey = self.needsInputModeSwitchKey
    guard needsKey != self.keyboardState.needsInputModeSwitchKey else { return }
    self.keyboardState.needsInputModeSwitchKey = needsKey
    SharedSettings().needsInputModeSwitchKey = needsKey
  }

  private func insertDeferredAppearanceText() {
    guard self.hasDeferredAppearanceInsert else { return }
    self.hasDeferredAppearanceInsert = false
    self.insertTranscribedText()
    self.checkForPendingLLMResult()
  }
}
