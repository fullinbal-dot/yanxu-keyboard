
import NaturalLanguage

import UIKit

extension KeyboardViewController {

  func setupLLMObservers() {
    Self.llmStartedObserver?.stopObserving()
    Self.llmCompleteObserver?.stopObserving()
    Self.llmFailedObserver?.stopObserving()
    Self.llmStartedObserver = TranscriptionBridge.observeDarwinNotification(
      DarwinNotificationName.llmProcessingStarted
    ) {
      DispatchQueue.main.async {
        guard let vc = Self.activeInstance else { return }
        guard LLMBridge.readRequest() != nil else { return }
        vc.keyboardState.isLLMProcessing = true
      }
    }

    Self.llmCompleteObserver = TranscriptionBridge.observeDarwinNotification(
      DarwinNotificationName.llmProcessingComplete
    ) {
      DispatchQueue.main.async {
        guard let vc = Self.activeInstance else { return }
        vc.insertLLMResult()
      }
    }

    Self.llmFailedObserver = TranscriptionBridge.observeDarwinNotification(
      DarwinNotificationName.llmProcessingFailed
    ) {
      DispatchQueue.main.async {
        Self.activeInstance?.checkForPendingLLMResult()
      }
    }
  }

  @discardableResult
  func autoApplyLLMIfNeeded(directText: String? = nil) -> Bool {
    if let directText {
      self.pendingAutoActionText = directText
      guard self.keyboardState.llmEnabled, self.keyboardState.hasUsableLLMModel else {
        self.failPendingLLMProcessing(.modelUnavailable)
        return true
      }
      guard !self.keyboardState.isDictationLocked, !self.keyboardState.isLLMProcessing else {
        self.failPendingLLMProcessing(.busy)
        return true
      }
      self.requestLLMProcessing(action: .removeRedundancy, customPromptId: nil, directText: directText)
      return true
    }
    // Manual actions are explicit and may operate on existing document text.
    guard self.keyboardState.llmEnabled, self.keyboardState.hasUsableLLMModel,
          !self.keyboardState.isDictationLocked, !self.keyboardState.isLLMProcessing else { return false }
    let selection = self.keyboardState.defaultLLMActionSelection
    guard selection.isSet, let resolved = selection.resolve(defaultAction: .removeRedundancy,
      customPrompts: self.keyboardState.llmCustomPrompts,
      disabledActions: self.keyboardState.disabledLLMActions) else { return false }
    self.requestLLMProcessing(action: resolved.action, customPromptId: resolved.customPromptId)
    return true
  }

  func requestLLMProcessing(action: LLMAction, customPromptId: UUID?, directText: String? = nil) {
    guard !self.keyboardState.isLLMProcessing else { return }
    let inputText: String
    if let directText {
      inputText = directText
      self.llmOriginalText = ""
      self.pendingAutoActionText = directText
    } else {
      let beforeText = textDocumentProxy.documentContextBeforeInput ?? ""
      guard !beforeText.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty else {
        self.keyboardState.llmError = .noTextBeforeCursor
        self.updateKeyboardHeight(actionBarVisible: false)
        return
      }
      inputText = beforeText
      self.llmOriginalText = beforeText
      self.pendingAutoActionText = nil
    }
    self.keyboardState.llmError = nil
    self.llmDocumentID = self.textDocumentProxy.documentIdentifier
    self.keyboardState.isLLMProcessing = true
    if directText == nil || self.keyboardState.llmTextHistory.isEmpty {
      // A manual action may include earlier editor text; its undo baseline
      // must be that full explicit selection, not a previous dictation alone.
      self.keyboardState.llmTextHistory = [inputText]
      self.keyboardState.llmHistoryIndex = 0
    } else {
      self.keyboardState.llmTextHistory = Array(self.keyboardState.llmTextHistory.prefix(
        self.keyboardState.llmHistoryIndex + 1))
    }
    let settings = SharedSettings()
    if settings.dictationSessionToken == nil {
      settings.dictationSessionToken = UUID().uuidString
      settings.synchronize()
    }
    let request = LLMRequest(text: inputText, action: action, customPromptId: customPromptId,
      language: Self.detectLanguage(from: inputText), requestID: UUID(),
      isAutomaticDictation: directText != nil)
    LLMBridge.clearResult()
    guard LLMBridge.writeRequest(request) else {
      self.failPendingLLMProcessing(.inferenceFailed)
      return
    }
    self.cancelProcessingTimeout()
    self.startProcessingTimeout()
    TranscriptionBridge.postDarwinNotification(DarwinNotificationName.requestLLMProcessing)
    DiagnosticLog.write("llm/kb: requested \(action.rawValue), text=\(inputText.count) chars")
  }

  func cancelAutomaticCleanupForDocumentChange() {
    guard self.pendingAutoActionText != nil || LLMBridge.readRequest()?.isAutomaticDictation == true else { return }
    if let request = LLMBridge.readRequest(), request.isAutomaticDictation == true {
      LLMBridge.clearRequest(matching: request.requestID)
      LLMBridge.clearResult()
    }
    self.cancelProcessingTimeout()
    self.pendingAutoActionText = nil
    self.llmOriginalText = ""
    self.llmDocumentID = nil
    self.keyboardState.clearLLMHistory()
    self.keyboardState.isLLMProcessing = false
    self.keyboardState.isProcessing = false
    self.keyboardState.llmError = nil
  }

  func retryPendingDictationCleanup() {
    guard let source = self.pendingAutoActionText, !self.keyboardState.isLLMProcessing else { return }
    self.autoApplyLLMIfNeeded(directText: source)
  }

  func checkForPendingLLMResult() {
    guard let request = LLMBridge.readRequest(), let response = LLMBridge.readResponse(),
          response.matches(request) else { return }
    if let failure = response.failure {
      self.failPendingLLMProcessing(failure)
    } else if let text = response.text, !text.isEmpty {
      self.insertLLMResult(text, request: request)
    } else {
      self.failPendingLLMProcessing(.inferenceFailed)
    }
  }

  func failPendingLLMProcessing(_ failure: LLMProcessingFailure) {
    let automatic = self.pendingAutoActionText != nil
    if let request = LLMBridge.readRequest() { LLMBridge.clearRequest(matching: request.requestID) }
    LLMBridge.clearResult()
    self.cancelProcessingTimeout()
    self.keyboardState.isLLMProcessing = false
    self.keyboardState.isProcessing = false
    self.llmDocumentID = nil
    if automatic {
      if let source = self.pendingAutoActionText, self.canInsertCurrentDictation,
         let output = DictationDelivery.resolve(original: source, cleaned: nil) {
        // Clear before insertion: another timeout/notification cannot insert twice.
        self.pendingAutoActionText = nil
        self.llmOriginalText = ""
        self.keyboardState.llmHistorySuffix = self.insertSpacedText(output.text).trailing
        self.keyboardState.llmTextHistory = [output.text]
        self.keyboardState.llmHistoryIndex = 0
        self.copyFinalTextToClipboardIfEnabled(output.text)
        self.keyboardState.dictationOutcome = .originalInserted
        self.acknowledgeFinalDictationInsertion()
        DiagnosticLog.write("llm/kb: inserted original fallback reason=\(failure.rawValue)")
      } else {
        // A cancelled recording or a different editor is not an insertion target.
        self.pendingAutoActionText = nil
      }
      self.keyboardState.llmError = nil
      self.updateKeyboardHeight(actionBarVisible: false)
      return
    }
    switch failure {
    case .modelUnavailable: self.keyboardState.llmError = .cleanupUnavailable
    case .timedOut, .backgroundExpired: self.keyboardState.llmError = .timedOut
    case .inferenceFailed, .busy, .unsafeResult: self.keyboardState.llmError = .processingFailed
    }
    self.updateKeyboardHeight(actionBarVisible: false)
  }

  private static func detectLanguage(from text: String) -> String? {
    let recognizer = NLLanguageRecognizer()
    recognizer.processString(text)
    guard let dominant = recognizer.dominantLanguage else { return nil }
    return dominant.rawValue
  }

  private func insertLLMResult() {
    self.checkForPendingLLMResult()
  }

  private func insertLLMResult(_ result: String, request: LLMRequest) {
    if request.isAutomaticDictation != true,
       self.llmDocumentID != self.textDocumentProxy.documentIdentifier {
      self.keyboardState.llmError = .documentChanged
      self.finishLLMInsertion()
      return
    }
    if request.isAutomaticDictation == true {
      guard self.canInsertCurrentDictation else {
        self.cancelAutomaticCleanupForDocumentChange()
        return
      }
      guard let source = self.pendingAutoActionText, source == request.text else {
        self.failPendingLLMProcessing(.inferenceFailed)
        return
      }
      guard let output = DictationDelivery.resolve(original: source, cleaned: result),
            !output.usedOriginal else {
        self.failPendingLLMProcessing(.inferenceFailed)
        return
      }
    }
    let expected = self.llmOriginalText
    // Automatic dictation does not even read documentContextBeforeInput.
    if !expected.isEmpty {
      let currentBeforeText = textDocumentProxy.documentContextBeforeInput ?? ""
      guard currentBeforeText == expected else {
        self.keyboardState.llmError = .documentChanged
        self.finishLLMInsertion()
        return
      }
      for _ in 0 ..< expected.count { textDocumentProxy.deleteBackward() }
    }
    if expected.isEmpty {
      self.keyboardState.llmHistorySuffix = self.insertSpacedText(result).trailing
    } else {
      let suffix = self.keyboardState.llmHistorySuffix
      let kept = expected.hasSuffix(suffix) ? suffix : ""
      textDocumentProxy.insertText(result + kept)
      self.keyboardState.llmHistorySuffix = kept
    }
    self.copyFinalTextToClipboardIfEnabled(result)
    if request.isAutomaticDictation == true {
      self.acknowledgeFinalDictationInsertion()
    }
    self.keyboardState.llmTextHistory.append(result)
    self.keyboardState.llmHistoryIndex = self.keyboardState.llmTextHistory.count - 1
    self.finishLLMInsertion()
  }

  private func finishLLMInsertion() {
    LLMBridge.clearResult()
    LLMBridge.clearRequest()
    self.cancelProcessingTimeout()
    self.keyboardState.isLLMProcessing = false
    self.keyboardState.isProcessing = false
    self.pendingAutoActionText = nil
    self.llmOriginalText = ""
    self.llmDocumentID = nil
  }

  private func navigateLLMHistory(to targetIndex: Int) {
    let currentIndex = self.keyboardState.llmHistoryIndex
    let suffix = self.keyboardState.llmHistorySuffix
    let currentExpected = self.keyboardState.llmTextHistory[currentIndex] + suffix

    let beforeText = textDocumentProxy.documentContextBeforeInput ?? ""
    guard beforeText.hasSuffix(currentExpected) else {
      self.keyboardState.clearLLMHistory()
      return
    }

    let targetText = self.keyboardState.llmTextHistory[targetIndex]

    self.isPerformingHistoryNavigation = true

    for _ in 0 ..< currentExpected.count {
      textDocumentProxy.deleteBackward()
    }

    textDocumentProxy.insertText(targetText + suffix)
    self.copyFinalTextToClipboardIfEnabled(targetText)
    self.keyboardState.llmHistoryIndex = targetIndex

    self.isPerformingHistoryNavigation = false
  }
}

extension KeyboardViewController {

  func undoLLM() {
    guard self.keyboardState.canUndoLLM else { return }
    self.navigateLLMHistory(to: self.keyboardState.llmHistoryIndex - 1)
  }

  func redoLLM() {
    guard self.keyboardState.canRedoLLM else { return }
    self.navigateLLMHistory(to: self.keyboardState.llmHistoryIndex + 1)
  }
}
