import Combine
import CoreML
@preconcurrency import FluidAudio
import Foundation

@MainActor
final class SenseVoiceTranscriptionService: ObservableObject {
  @Published private(set) var loadState = ModelLoadState.unloaded
  private var manager: SenseVoiceFP32Adapter?
  private var loadTask: Task<Void, Never>?
  private var generation = 0

  func loadModel(from directory: URL) async {
    if let loadTask {
      await loadTask.value
      return
    }
    self.generation += 1
    let generation = self.generation
    self.loadState = .loading
    // FP16 and INT8 SenseVoice exports overflow on CPU/GPU. iOS 27 prevents
    // background ANE inference, so use the pinned FP32 export with CPUOnly.
    // This intentionally never calls SenseVoiceManager.load() (implicit network).
    let task = Task<Void, Never>.detached(priority: .userInitiated) { [weak self] in
      var stage = "receipt"
      do {
        guard SenseVoiceArtifacts.isComplete(at: directory) else {
          throw SenseVoiceDownloadError.integrityMismatch
        }
        try Task.checkCancellation()
        let config = MLModelConfiguration()
        config.computeUnits = .cpuOnly
        stage = "preprocessor-load"
        let preprocessor = try MLModel(
          contentsOf: directory.appendingPathComponent("SenseVoicePreprocessor.mlmodelc"), configuration: config)
        stage = "fp32-encoder-load"
        let encoder = try MLModel(
          contentsOf: directory.appendingPathComponent("SenseVoiceSmall_fp32.mlmodelc"), configuration: config)
        stage = "vocabulary-load"
        let data = try Data(contentsOf: directory.appendingPathComponent("vocab.json"))
        let tokens = try JSONDecoder().decode([String].self, from: data)
        let vocabulary = Dictionary(uniqueKeysWithValues: tokens.enumerated().map { ($0.offset, $0.element) })
        let models = SenseVoiceModels(preprocessor: preprocessor, encoder: encoder, vocabulary: vocabulary)
        let manager = SenseVoiceFP32Adapter(models: models)
        try Task.checkCancellation()
        await MainActor.run { [weak self] in
          guard let self, self.generation == generation else { return }
          self.manager = manager
          self.loadState = .loaded
          DiagnosticLog.write("sensevoice: loaded local FP32 CPUOnly model")
        }
      } catch {
        let message = error.localizedDescription
        let failedStage = stage
        let technical = Self.technicalErrorDescription(error)
        await MainActor.run { [weak self] in
          guard let self, self.generation == generation else { return }
          self.loadState = .error(message)
          DiagnosticLog.write("sensevoice: model load failed stage=\(failedStage) \(technical)")
        }
      }
    }
    self.loadTask = task
    await task.value
    if self.generation == generation { self.loadTask = nil }
  }

  func waitForLoad() async {
    await self.loadTask?.value
  }

  func unloadModel() {
    self.generation += 1
    self.loadTask?.cancel()
    self.loadTask = nil
    self.manager = nil
    self.loadState = .unloaded
  }

  func transcribe(audioSamples: [Float]) async -> TranscriptionResult {
    guard let manager, self.loadState == .loaded else { return .failed("SenseVoice model not loaded") }
    guard !audioSamples.isEmpty else { return .failed("No audio samples") }
    guard audioSamples.count >= 1_600 else { return .noSpeech }
    guard audioSamples.allSatisfy(\.isFinite) else { return .failed("Invalid audio samples") }
    let started = ContinuousClock.now
    do {
      let ranges = SenseVoiceAudioChunks.ranges(for: audioSamples)
      var parts: [String] = []
      for range in ranges {
        try Task.checkCancellation()
        let text = try await manager.transcribe(audio: Array(audioSamples[range]))
        parts.append(text.trimmingCharacters(in: .whitespacesAndNewlines))
      }
      let text = SenseVoiceAudioChunks.joined(parts)
      DiagnosticLog.write("sensevoice: \(ranges.count) local chunks completed in \(started.duration(to: .now))")
      guard !text.isEmpty else { return .noSpeech }
      return .text(TranscriptionOutput(text: text, firstWordStart: nil, lastWordEnd: nil))
    } catch {
      DiagnosticLog.write("sensevoice: local transcription failed \(Self.technicalErrorDescription(error))")
      return .failed(error.localizedDescription)
    }
  }

  private nonisolated static func technicalErrorDescription(_ error: Error) -> String {
    let technical = error as NSError
    var detail = "domain=\(technical.domain) code=\(technical.code) description=\(technical.localizedDescription)"
    if let underlying = technical.userInfo[NSUnderlyingErrorKey] as? NSError {
      detail += " underlyingDomain=\(underlying.domain) underlyingCode=\(underlying.code)"
        + " underlyingDescription=\(underlying.localizedDescription)"
    }
    return detail
  }
}
