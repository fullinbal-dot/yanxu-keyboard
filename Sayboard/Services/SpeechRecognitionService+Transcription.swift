
import Accelerate
import Foundation

extension SpeechRecognitionService {

  func reportSignalStats(samples: [Float], engine: String, loadState: String) {
    var peak: Float = 0
    var mean: Float = 0
    vDSP_maxmgv(samples, 1, &peak, vDSP_Length(samples.count))
    vDSP_rmsqv(samples, 1, &mean, vDSP_Length(samples.count))
    let assumedDuration = Double(samples.count) / 16_000
    DiagnosticLog.write(
      "transcribe: engine=\(engine) load=\(loadState) samples=\(samples.count) "
        + "peak=\(peak) rms=\(mean) assumedDuration=\(String(format: "%.2f", assumedDuration))s"
    )
  }

  func styled(_ text: String, host: String?) -> String {
    let resolvedStyle = AppStyleStore().resolvedStyle(
      hostBundleId: host,
      defaultStyle: self.settings.defaultWritingStyle,
    )
    let formatted = TextStyleFormatter.format(text, style: resolvedStyle)
    return SnippetExpander.expand(formatted, snippets: self.settings.snippets)
  }

  func runFinalTranscription(samples: [Float], stylingHost: String?) async {
    let holdID = self.currentKeyboardHoldRequestID
    self.settings.synchronize()
    if let holdID, self.settings.keyboardCancelledHoldRequestID == holdID
      || self.settings.keyboardHoldRequestID != holdID
    {
      self.currentTranscription = ""
      return
    }
    let engine = self.settings.selectedVariant.engine
    let loadState = String(describing: self.activeLoadState)

    guard !samples.isEmpty else {
      DiagnosticLog.write("transcribe: ABORT — 0 samples reached the model")
      self.settings.lastDictationOutcome = .engineFailed
      return
    }

    self.reportSignalStats(samples: samples, engine: String(describing: engine), loadState: loadState)

    let result: TranscriptionResult =
      switch engine {
      case .whisperKit:
        await self.whisperService.transcribe(audioSamples: samples)
      case .parakeet:
        await self.parakeetService.transcribe(audioSamples: samples)
      case .moonshine:
        await self.moonshineService.transcribe(audioSamples: samples)
      case .senseVoice:
        await self.senseVoiceService.transcribe(audioSamples: samples)
      }

    switch result {
    case .text: self.settings.lastDictationOutcome = nil
    case .noSpeech: self.settings.lastDictationOutcome = .noSpeech
    case .failed: self.settings.lastDictationOutcome = .engineFailed
    }

    if case .text(let output) = result {
      self.settings.synchronize()
      if let holdID, self.settings.keyboardCancelledHoldRequestID == holdID
        || self.settings.keyboardHoldRequestID != holdID
      {
        self.currentTranscription = ""
        self.currentWordBoundaries = nil
        DiagnosticLog.write("transcribe: cancelled keyboard hold discarded")
        return
      }
      let sanitizedText = TextSanitizer.sanitize(output.text)
      let bridgeText = self.styled(sanitizedText, host: stylingHost)
      self.currentTranscription = bridgeText

      self.settings.chargeFreeWords(WordCounter.count(bridgeText))

      TranscriptionBridge.writeTranscription(bridgeText, requestID: holdID)

      if let start = output.firstWordStart, let end = output.lastWordEnd {
        self.currentWordBoundaries = (start: start, end: end)
      } else {
        self.currentWordBoundaries = nil
      }

      DiagnosticLog.write("transcribe: SUCCESS \(bridgeText.count) chars -> bridge")
    } else {
      self.currentWordBoundaries = nil
      let reason = if case .failed(let message) = result { message } else { "no speech detected" }
      DiagnosticLog.write("transcribe: NO TEXT — \(reason)")
    }
  }

  func saveHistoryRecord() {
    let recorded = self.audioRecorder.stopRecording()
    defer {
      // Only this capture's temporary file; never enumerate or purge older recordings.
      if let recorded { try? FileManager.default.removeItem(at: recorded.url) }
      self.currentAudioFileName = nil
      self.currentWordBoundaries = nil
    }
    self.settings.synchronize()
    guard self.settings.retainDictationHistory, !self.currentTranscription.isEmpty else { return }
    let duration = recorded?.duration ?? Double(self.accumulator.samples.count) / 16_000
    if HistoryStore.shared.saveTextRecord(text: self.currentTranscription, duration: duration) {
      HistoryStore.shared.applyRetentionPolicy()
      self.historySaveGeneration += 1
    }
  }
}
