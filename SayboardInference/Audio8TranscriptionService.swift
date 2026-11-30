import Combine
import CoreML
import Foundation
@preconcurrency import ASRKit

@MainActor
final class Audio8TranscriptionService: ObservableObject {
  @Published private(set) var loadState = ModelLoadState.unloaded
  private let modelQueue = Audio8SerialModelQueue()
  private var loadTask: Task<Void, Never>?
  private var loadCancellation: ASRTranscriber.CancellationToken?
  private var transcriptionCancellations: [UUID: ASRTranscriber.CancellationToken] = [:]
  private var generation: UInt64 = 0

  func loadModel(from directory: URL) async {
    if let loadTask {
      let cancellation = self.loadCancellation
      await withTaskCancellationHandler {
        await loadTask.value
      } onCancel: {
        cancellation?.cancel()
      }
      return
    }
    self.generation &+= 1
    let generation = self.generation
    let cancellation = ASRTranscriber.CancellationToken()
    let modelQueue = self.modelQueue
    self.loadCancellation = cancellation
    self.loadState = .loading
    let task = Task { @MainActor [weak self] in
      let outcome = await modelQueue.load(from: directory, cancellation: cancellation)
      guard let self, self.generation == generation else { return }
      if cancellation.isCancelled {
        self.modelQueue.unload()
        self.loadState = .unloaded
        return
      }
      switch outcome {
      case .loaded: self.loadState = .loaded
      case .cancelled: self.loadState = .unloaded
      case .failed(let message): self.loadState = .error(message)
      }
    }
    self.loadTask = task
    await withTaskCancellationHandler {
      await task.value
    } onCancel: {
      cancellation.cancel()
    }
    if self.generation == generation {
      self.loadTask = nil
      self.loadCancellation = nil
    }
  }

  func waitForLoad() async {
    let cancellation = self.loadCancellation
    await withTaskCancellationHandler {
      await self.loadTask?.value
    } onCancel: {
      cancellation?.cancel()
    }
  }

  func unloadModel() {
    self.generation &+= 1
    self.loadCancellation?.cancel()
    self.loadTask?.cancel()
    self.loadTask = nil
    self.loadCancellation = nil
    for cancellation in self.transcriptionCancellations.values { cancellation.cancel() }
    self.transcriptionCancellations.removeAll()
    self.loadState = .unloaded
    // Disposal stays on the same queue as model creation and inference.
    self.modelQueue.unload()
  }

  func unloadModelAndWait() async {
    self.unloadModel()
    await self.modelQueue.unloadAndWait()
  }

  func transcribe(audioSamples: [Float]) async -> TranscriptionResult {
    guard self.loadState == .loaded else { return .failed("Audio8 model not loaded") }
    guard !audioSamples.isEmpty else { return .failed("No audio samples") }
    let generation = self.generation
    let identifier = UUID()
    let cancellation = ASRTranscriber.CancellationToken()
    self.transcriptionCancellations[identifier] = cancellation
    defer { self.transcriptionCancellations.removeValue(forKey: identifier) }
    let result = await withTaskCancellationHandler {
      await self.modelQueue.transcribe(audioSamples, cancellation: cancellation)
    } onCancel: {
      cancellation.cancel()
    }
    guard self.generation == generation, !Task.isCancelled, !cancellation.isCancelled else {
      return .failed("Audio8 transcription cancelled")
    }
    return result
  }
}

private enum Audio8LoadOutcome: Sendable {
  case loaded
  case cancelled
  case failed(String)
}

/// The only unchecked boundary: the non-Sendable SDK instance never leaves this
/// owner, and every read, replacement, inference and explicit release runs on queue.
private final class Audio8SerialModelQueue: @unchecked Sendable {
  private let queue = DispatchQueue(label: "app.sayboard.audio8.inference", qos: .userInitiated)
  private var transcriber: ASRTranscriber?

  func load(from directory: URL, cancellation: ASRTranscriber.CancellationToken) async -> Audio8LoadOutcome {
    await withCheckedContinuation { continuation in
      self.queue.async {
        let started = ContinuousClock.now
        let outcome: Audio8LoadOutcome = autoreleasepool {
          guard !cancellation.isCancelled else { return .cancelled }
          self.transcriber = nil
          do {
            var options = ASRTranscriber.Options()
            options.computeUnits = .cpuOnly
            options.maxNewTokens = 256
            let transcriber = try ASRTranscriber(bundleURL: directory, options: options)
            guard !cancellation.isCancelled else { return .cancelled }
            self.transcriber = transcriber
            // No warmUp: load the actual CPU bucket only when a chunk needs it.
            return .loaded
          } catch {
            return cancellation.isCancelled ? .cancelled : .failed(error.localizedDescription)
          }
        }
        DiagnosticLog.write("audio8: model-load elapsed=\(started.duration(to: .now))")
        continuation.resume(returning: outcome)
      }
    }
  }

  func unload() {
    self.queue.async { autoreleasepool { self.transcriber = nil } }
  }

  func unloadAndWait() async {
    await withCheckedContinuation { continuation in
      self.queue.async {
        autoreleasepool { self.transcriber = nil }
        continuation.resume()
      }
    }
  }

  func transcribe(_ samples: [Float], cancellation: ASRTranscriber.CancellationToken) async -> TranscriptionResult {
    await withCheckedContinuation { continuation in
      self.queue.async {
        let started = ContinuousClock.now
        let ranges = Audio8AudioChunks.ranges(for: samples)
        let result: TranscriptionResult = autoreleasepool {
          guard !cancellation.isCancelled else { return .failed("Audio8 transcription cancelled") }
          guard let transcriber = self.transcriber else { return .failed("Audio8 model not loaded") }
          do {
            var parts: [String] = []
            for (index, range) in ranges.enumerated() {
              guard !cancellation.isCancelled else { return .failed("Audio8 transcription cancelled") }
              let text: String = try autoreleasepool {
                var chunk = Array(samples[range])
                // Preserve all input, including a whole recording shorter than
                // 250 ms; pad that SDK format minimum instead of discarding it.
                if chunk.count < Audio8AudioChunks.minimumSamples {
                  chunk.append(contentsOf: repeatElement(0, count: Audio8AudioChunks.minimumSamples - chunk.count))
                }
                let output = try transcriber.transcribe(chunk, cancellation: cancellation)
                DiagnosticLog.write("audio8: chunk=\(index + 1)/\(ranges.count) mel=\(output.timings.mel) tower=\(output.timings.tower) decode=\(output.timings.decode) total=\(output.timings.total)")
                return output.text.trimmingCharacters(in: .whitespacesAndNewlines)
              }
              parts.append(text)
            }
            guard !cancellation.isCancelled else { return .failed("Audio8 transcription cancelled") }
            let text = SenseVoiceAudioChunks.joined(parts)
            return text.isEmpty ? .noSpeech : .text(TranscriptionOutput(text: text, firstWordStart: nil, lastWordEnd: nil))
          } catch {
            return .failed(cancellation.isCancelled ? "Audio8 transcription cancelled" : error.localizedDescription)
          }
        }
        DiagnosticLog.write("audio8: transcription chunks=\(ranges.count) elapsed=\(started.duration(to: .now))")
        continuation.resume(returning: result)
      }
    }
  }
}
