import UIKit

extension KeyboardViewController {
  private static let standaloneHistoryQueue = DispatchQueue(label: "org.yanxu.logos.text-history", qos: .utility)
  func prepareStandaloneDictation() {
    if self.standaloneCapture == nil {
      let capture = KeyboardMicrophoneCapture(mount: { [weak self] surface in
        self?.view.addSubview(surface)
      })
      let client = StandaloneInferenceClient()
      self.standaloneCapture = capture
      self.standaloneClient = client
      capture.onStarted = { [weak self] in
        guard let self else { return }
        guard self.standaloneHolding, self.canInsertCurrentDictation else {
          self.standaloneCapture?.cancel()
          return
        }
        self.keyboardState.isRecording = true
        DiagnosticLog.write("standalone/kb: microphone started")
      }
      capture.onAudio = { [weak self] data, sampleRate in
        guard let self, let id = self.dictationRequestID, self.canInsertCurrentDictation else { return }
        self.standaloneClient?.append(id: id, audio: data, sampleRate: sampleRate)
        let level: Float = data.withUnsafeBytes { buffer in
          let samples = buffer.bindMemory(to: Float.self)
          guard !samples.isEmpty else { return 0 }
          let sum = samples.reduce(Float(0)) { $0 + $1 * $1 }
          return min(1, sqrt(sum / Float(samples.count)) * 12)
        }
        self.keyboardState.audioLevel = level
      }
      capture.onStopped = { [weak self] in self?.finishStandaloneCapture() }
      capture.onFailure = { [weak self] in self?.failStandaloneCapture() }
    }
    self.standaloneCapture?.prepare()
    self.standaloneClient?.prepare()
  }

  func startStandaloneDictation() {
    guard !self.standaloneHolding, !self.keyboardState.isProcessing,
          !self.keyboardState.isLLMProcessing else { return }
    if self.standaloneCapture == nil { self.prepareStandaloneDictation() }
    let id = UUID()
    self.dictationRequestID = id
    self.dictationDocumentID = self.textDocumentProxy.documentIdentifier
    self.standaloneHolding = true
    self.standaloneFinishing = false
    self.keyboardState.clearLLMHistory()
    self.keyboardState.dictationOutcome = nil
    self.keyboardState.llmError = nil
    let settings = SharedSettings()
    settings.keyboardCancelledHoldRequestID = nil
    settings.keyboardHoldRequestID = id.uuidString
    settings.keyboardRequestedDictation = false
    settings.synchronize()
    self.standaloneClient?.begin(id: id) { [weak self] accepted in
      guard let self, self.dictationRequestID == id else { return }
      if !accepted { self.failStandaloneCapture() }
    }
    DiagnosticLog.write("standalone/kb: press request=\(id.uuidString)")
    self.standaloneCapture?.start()
  }

  func stopStandaloneDictation() {
    guard self.standaloneHolding else { return }
    self.standaloneHolding = false
    self.keyboardState.isRecording = false
    self.keyboardState.audioLevel = 0
    self.keyboardState.isProcessing = true
    DiagnosticLog.write("standalone/kb: release, stopping microphone")
    self.standaloneCapture?.stop()
  }

  private func finishStandaloneCapture() {
    guard let id = self.dictationRequestID, !self.standaloneFinishing else { return }
    self.standaloneHolding = false
    self.keyboardState.isRecording = false
    self.keyboardState.audioLevel = 0
    self.keyboardState.isProcessing = true
    self.standaloneFinishing = true
    DiagnosticLog.write("standalone/kb: capture stopped, processing without microphone")
    self.standaloneClient?.finish(id: id) { [weak self] reply in
      guard let self, self.dictationRequestID == id else { return }
      guard self.canInsertCurrentDictation else { self.cancelStandaloneDictation(); return }
      switch reply.phase {
      case "polishing":
        self.keyboardState.isRecording = false
        self.keyboardState.isProcessing = false
        self.keyboardState.isLLMProcessing = true
      case "done", "failed":
        let original = reply.original ?? ""
        let output = DictationDelivery.resolve(original: original,
          cleaned: reply.phase == "done" ? reply.text : nil)
        // A final text can also arrive from a worker that does not need raw fallback.
        let finalText = output?.text ?? (reply.phase == "done" ? reply.text : nil)
        if let finalText, !finalText.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty {
          self.keyboardState.llmHistorySuffix = self.insertSpacedText(finalText).trailing
          self.copyFinalTextToClipboardIfEnabled(finalText)
          self.acknowledgeFinalDictationInsertion()
          Self.standaloneHistoryQueue.async {
            if HistoryStore.shared.saveTextRecord(text: finalText, id: id) {
              HistoryStore.shared.applyRetentionPolicy()
            }
          }
          if output?.usedOriginal == true {
            DiagnosticLog.write("keyboard-notice: originalInserted")
          }
        } else {
          DiagnosticLog.write("keyboard-notice: recognitionFailed")
        }
        self.resetStandaloneState()
      default:
        self.keyboardState.isRecording = false
        self.keyboardState.isProcessing = true
        self.keyboardState.isLLMProcessing = false
      }
    }
  }

  func cancelStandaloneDictation() {
    let id = self.dictationRequestID
    if let id { SharedSettings().keyboardCancelledHoldRequestID = id.uuidString }
    self.standaloneCapture?.cancel()
    self.standaloneClient?.cancel(id: id)
    self.resetStandaloneState()
  }

  private func failStandaloneCapture() {
    DiagnosticLog.write("standalone/kb: capture or worker unavailable")
    DiagnosticLog.write("keyboard-notice: recognitionFailed")
    self.cancelStandaloneDictation()
  }

  private func resetStandaloneState() {
    self.standaloneHolding = false
    self.standaloneFinishing = false
    self.dictationRequestID = nil
    self.dictationDocumentID = nil
    self.keyboardState.isRecording = false
    self.keyboardState.isProcessing = false
    self.keyboardState.isLLMProcessing = false
    self.keyboardState.audioLevel = 0
  }
}
