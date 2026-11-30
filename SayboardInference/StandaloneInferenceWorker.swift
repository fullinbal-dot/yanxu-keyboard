import Foundation

@MainActor
final class StandaloneInferenceWorker {
  private let speech = SenseVoiceTranscriptionService()
  private let audio8 = Audio8TranscriptionService()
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
        self.audio8.unloadModel()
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
    let recognition = await self.recognize(samples: samples)
    self.speech.unloadModel()
    await self.audio8.unloadModelAndWait()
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

  private func recognize(samples: [Float]) async -> TranscriptionResult {
    switch SharedSettings().standaloneSpeechBackend {
    case .audio8:
      guard let directory = Bundle(for: InferenceAudioUnit.self).url(forResource: "ASRModels", withExtension: "bundle") else {
        DiagnosticLog.write("audio8: bundled model missing")
        return .failed("Audio8 model missing")
      }
      await self.audio8.loadModel(from: directory)
      guard !Task.isCancelled else { return .failed("cancelled") }
      return await self.audio8.transcribe(audioSamples: samples)
    case .senseVoice:
      guard let directory = StandaloneModelPaths.speechModel else { return .failed("SenseVoice model missing") }
      await self.speech.loadModel(from: directory)
      guard !Task.isCancelled else { return .failed("cancelled") }
      return await self.speech.transcribe(audioSamples: samples)
    }
  }

}
