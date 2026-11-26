import Foundation

@MainActor
final class StandaloneInferenceWorker {
  private let speech = SenseVoiceTranscriptionService()
  private let textModel = LLMInferenceService()
  private var task: Task<Void, Never>?
  private var requestID: String?

  func start(requestID: String, samples: [Float], channel: InferenceMessageChannel) {
    let predecessor = self.task
    predecessor?.cancel()
    self.textModel.cancelProcessing()
    self.requestID = requestID
    self.task = Task { @MainActor [weak self] in
      // Avoid overlapping model/context use after a cancelled previous request.
      await predecessor?.value
      guard let self, !Task.isCancelled, channel.isCurrent(requestID) else { return }
      await self.run(requestID: requestID, samples: samples, channel: channel)
      if self.requestID == requestID { self.task = nil }
    }
  }

  func cancel(requestID: String?, releaseModels: Bool) {
    guard requestID == nil || self.requestID == requestID else { return }
    let finishing = self.task
    finishing?.cancel()
    self.textModel.cancelProcessing()
    self.requestID = nil
    if releaseModels {
      Task { @MainActor [weak self] in
        await finishing?.value
        guard let self, self.requestID == nil else { return }
        self.speech.unloadModel()
        self.textModel.unloadModel()
      }
    }
  }

  private func run(requestID: String, samples: [Float], channel: InferenceMessageChannel) async {
    guard !samples.isEmpty else {
      channel.update(requestID, phase: .failed, error: "noSpeech")
      return
    }
    // The ASR and text model intentionally never remain loaded together.
    self.textModel.unloadModel()
    guard let speechDirectory = StandaloneModelPaths.speechModel else {
      channel.update(requestID, phase: .failed, error: "speechModelMissing")
      return
    }
    if self.speech.loadState != .loaded { await self.speech.loadModel(from: speechDirectory) }
    guard !Task.isCancelled, channel.isCurrent(requestID) else {
      self.speech.unloadModel()
      return
    }
    guard self.speech.loadState == .loaded else {
      channel.update(requestID, phase: .failed, error: "speechModelUnavailable")
      return
    }
    let recognition = await self.speech.transcribe(audioSamples: samples)
    self.speech.unloadModel()
    guard !Task.isCancelled, channel.isCurrent(requestID) else { return }
    let original: String
    switch recognition {
    case .text(let output): original = output.text
    case .noSpeech:
      channel.update(requestID, phase: .failed, error: "noSpeech")
      return
    case .failed:
      channel.update(requestID, phase: .failed, error: "recognitionFailed")
      return
    }
    guard !original.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty else {
      channel.update(requestID, phase: .failed, error: "noSpeech")
      return
    }
    channel.update(requestID, phase: .polishing, original: original)
    let settings = SharedSettings()
    guard settings.llmEnabled else {
      channel.update(requestID, phase: .done, original: original, text: original)
      return
    }
    let variant = settings.selectedLLMVariant
    guard let file = StandaloneModelPaths.textModel(for: variant),
          FileManager.default.fileExists(atPath: file.path) else {
      DiagnosticLog.write("standalone: selected text model unavailable; returning original")
      channel.update(requestID, phase: .done, original: original, text: original, error: "textModelUnavailable")
      return
    }
    await self.textModel.loadModel(variant: variant, path: file.path)
    guard !Task.isCancelled, channel.isCurrent(requestID) else { return }
    guard self.textModel.loadState == .loaded else {
      channel.update(requestID, phase: .done, original: original, text: original, error: "textModelUnavailable")
      return
    }
    let cleaned = await self.textModel.process(systemPrompt: ConservativeDictationCleanup.systemPrompt,
      userText: original)
    guard !Task.isCancelled, channel.isCurrent(requestID) else { return }
    let output = DictationDelivery.resolve(original: original, cleaned: cleaned)
    channel.update(requestID, phase: .done, original: original, text: output?.text ?? original,
      error: output?.usedOriginal == true ? "cleanupFailedOriginalReturned" : nil)
    DiagnosticLog.write("standalone: local dictation completed")
  }
}
