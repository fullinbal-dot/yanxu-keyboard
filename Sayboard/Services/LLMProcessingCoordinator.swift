import Foundation
import UIKit

@MainActor
final class LLMProcessingCoordinator: ObservableObject {
  let inferenceService = LLMInferenceService()
  weak var speechService: SpeechRecognitionService?
  weak var downloadService: LLMDownloadService?
  @Published private(set) var isProcessing = false

  private static let safetyMarginSeconds: TimeInterval = 5
  private static let inferenceTimeoutSeconds: TimeInterval = 120
  private var requestObserver: DarwinNotificationObserver?
  private var backgroundTaskID = UIBackgroundTaskIdentifier.invalid
  private var backgroundExpired = false
  private var activeRequestID: UUID?

  func setupObservers() {
    self.requestObserver = TranscriptionBridge.observeDarwinNotification(
      DarwinNotificationName.requestLLMProcessing
    ) { [weak self] in
      Task { @MainActor [weak self] in
        // ASR may clear its session token immediately after writing the
        // transcript. The correlated private bridge request survives that phase
        // boundary and is the authority for starting cleanup.
        guard LLMBridge.readRequest()?.canStartProcessing == true else { return }
        await self?.handleProcessingRequest()
      }
    }
  }

  private func handleProcessingRequest() async {
    guard let request = LLMBridge.readRequest(), request.canStartProcessing else { return }
    guard !self.isProcessing else {
      if self.activeRequestID == request.requestID { return }
      self.fail(.busy, request: request)
      return
    }
    let settings = SharedSettings()
    settings.synchronize()
    guard !settings.isDictationLocked else {
      self.fail(.inferenceFailed, request: request)
      return
    }
    guard let downloadService = self.downloadService, downloadService.hasUsableModel,
          let modelPath = downloadService.modelFileURL(for: settings.selectedLLMVariant)?.path else {
      self.fail(.modelUnavailable, request: request)
      return
    }

    self.isProcessing = true
    self.activeRequestID = request.requestID
    self.backgroundExpired = false
    settings.isLLMProcessing = true
    TranscriptionBridge.postDarwinNotification(DarwinNotificationName.llmProcessingStarted)
    self.beginInferenceBackgroundTask(request: request)
    defer {
      self.endInferenceBackgroundTask()
      self.inferenceService.unloadModel()
      self.isProcessing = false
      self.activeRequestID = nil
      settings.isLLMProcessing = false
      // The keyboard consumes the matching request and response together. Never
      // clear a newer request here after a timeout/retry has superseded this one.
    }

    if let speechService = self.speechService {
      await speechService.unloadForLLMProcessing()
    }
    if self.inferenceService.loadState != .loaded {
      await self.inferenceService.loadModel(variant: settings.selectedLLMVariant, path: modelPath)
    }
    guard !self.backgroundExpired, LLMBridge.readRequest()?.requestID == request.requestID else { return }
    guard self.inferenceService.loadState == .loaded else {
      self.fail(.modelUnavailable, request: request)
      return
    }

    let automatic = request.isAutomaticDictation == true
    let systemPrompt = self.buildSystemPrompt(for: request, settings: settings)
    let prefill = !automatic && request.action.continuesInput ? request.text : ""
    let outcome = await self.runInferenceWithTimeout(
      systemPrompt: systemPrompt, userText: request.text, assistantPrefill: prefill
    )
    guard !self.backgroundExpired else { return }
    switch outcome {
    case .timedOut:
      self.fail(.timedOut, request: request)
    case let .output(result):
      guard let result, !result.isEmpty else {
        self.fail(.inferenceFailed, request: request)
        return
      }
      // Automatic dictation must not apply a host writing style or a custom
      // summarization prompt. Both can alter case, meaning or named entities.
      let finalResult = automatic ? result : self.styled(result, action: request.action,
        host: OnboardingTextEntry.stylingHost(settings.hostBundleId), settings: settings)
      // Prompt constraints guide cleanup; successful model text is returned
      // without a content-fidelity veto. Technical failures use the failure
      // response above so the keyboard can apply its raw-transcript fallback.
      if LLMBridge.writeResult(finalResult, requestID: request.requestID) {
        TranscriptionBridge.postDarwinNotification(DarwinNotificationName.llmProcessingComplete)
        DiagnosticLog.write("llm: complete, result=\(finalResult.count) chars")
      }
    }
  }

  private func fail(_ failure: LLMProcessingFailure, request: LLMRequest) {
    if LLMBridge.writeFailure(failure, requestID: request.requestID) {
      TranscriptionBridge.postDarwinNotification(DarwinNotificationName.llmProcessingFailed)
    }
  }

  private func beginInferenceBackgroundTask(request: LLMRequest) {
    self.backgroundTaskID = UIApplication.shared.beginBackgroundTask(withName: "LLMInference") { [weak self] in
      Task { @MainActor [weak self] in
        guard let self, self.isProcessing, self.activeRequestID == request.requestID else { return }
        self.backgroundExpired = true
        self.inferenceService.cancelProcessing()
        self.fail(.backgroundExpired, request: request)
        self.endInferenceBackgroundTask()
      }
    }
  }

  private func endInferenceBackgroundTask() {
    guard self.backgroundTaskID != .invalid else { return }
    UIApplication.shared.endBackgroundTask(self.backgroundTaskID)
    self.backgroundTaskID = .invalid
  }

  private func styled(_ text: String, action: LLMAction, host: String?, settings: SharedSettings) -> String {
    guard action != .addPunctuation, action != .fixGrammar else { return text }
    let style = AppStyleStore().resolvedStyle(hostBundleId: host, defaultStyle: settings.defaultWritingStyle)
    return TextStyleFormatter.format(text, style: style)
  }

  private func buildSystemPrompt(for request: LLMRequest, settings: SharedSettings) -> String {
    if request.isAutomaticDictation == true { return LLMPromptTemplates.conservativeDictationPrompt }
    if let id = request.customPromptId, let custom = settings.llmCustomPrompts.first(where: { $0.id == id }) {
      return LLMPromptTemplates.systemPrompt(for: custom, language: request.language)
    }
    return LLMPromptTemplates.systemPrompt(for: request.action, language: request.language)
  }

  private enum InferenceOutcome: Sendable {
    case output(String?)
    case timedOut
  }

  private func runInferenceWithTimeout(systemPrompt: String, userText: String,
                                      assistantPrefill: String) async -> InferenceOutcome {
    let remaining = UIApplication.shared.backgroundTimeRemaining
    let timeout = remaining < .greatestFiniteMagnitude
      ? min(Self.inferenceTimeoutSeconds, max(remaining - Self.safetyMarginSeconds, 0))
      : Self.inferenceTimeoutSeconds
    guard timeout > 0 else { return .timedOut }
    return await withTaskGroup(of: InferenceOutcome.self) { group in
      group.addTask {
        .output(await self.inferenceService.process(systemPrompt: systemPrompt,
          userText: userText, assistantPrefill: assistantPrefill))
      }
      group.addTask {
        try? await Task.sleep(for: .seconds(timeout))
        return .timedOut
      }
      let outcome = await group.next() ?? .output(nil)
      group.cancelAll()
      return outcome
    }
  }
}
