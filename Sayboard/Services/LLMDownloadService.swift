import Combine
import Foundation

/// Registry of text models already present in the app's local model directory.
/// The existing class name is retained for the app's service references.
@MainActor
final class LLMDownloadService: ObservableObject {

  init() {
    self.verifyExistingModels()
  }

  @Published var variantStates = [LLMModelVariant: ModelDownloadState]()
  @Published var selectedVariant: LLMModelVariant = SharedSettings().selectedLLMVariant

  var hasUsableModel: Bool {
    self.isDownloaded(SharedSettings().selectedLLMVariant)
  }

  func state(for variant: LLMModelVariant) -> ModelDownloadState {
    self.variantStates[variant] ?? .notDownloaded
  }

  func isDownloaded(_ variant: LLMModelVariant) -> Bool {
    self.state(for: variant) == .downloaded
  }

  func selectVariant(_ variant: LLMModelVariant) {
    SharedSettings().selectedLLMVariant = variant
    self.selectedVariant = variant
    self.syncHasUsableModel()
  }

  func modelFileURL(for variant: LLMModelVariant) -> URL? {
    LLMModelStorageManager.modelFileURL(for: variant)
  }

  func verifyExistingModels() {
    for variant in LLMModelVariant.allCases {
      self.variantStates[variant] = LLMModelStorageManager.isDownloaded(variant) ? .downloaded : .notDownloaded
    }
    self.ensureValidSelection()
    self.syncHasUsableModel()
  }

  func syncHasUsableModel() {
    SharedSettings().hasUsableLLMModel = self.hasUsableModel
  }

  func deleteModel(variant: LLMModelVariant) {
    do {
      try LLMModelStorageManager.delete(variant)
    } catch {
      DiagnosticLog.write("llm models: DELETE FAILED \(variant.rawValue): \(error)")
    }
    self.verifyExistingModels()
    if !self.hasUsableModel {
      SharedSettings().llmEnabled = false
    }
  }

  private func ensureValidSelection() {
    let settings = SharedSettings()
    let current = settings.selectedLLMVariant
    if self.isDownloaded(current) {
      self.selectedVariant = current
    } else if let local = LLMModelVariant.allCases.first(where: { self.isDownloaded($0) }) {
      settings.selectedLLMVariant = local
      self.selectedVariant = local
    }
  }
}
