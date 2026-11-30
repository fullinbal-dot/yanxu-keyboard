import Combine
import Foundation

/// Registry of speech models already present in the app's local model directory.
/// The existing class name is retained for the app's service references.
@MainActor
final class ModelDownloadService: ObservableObject {

  init() {
    self.verifyExistingModels()
  }

  @Published var variantStates = [ModelVariant: ModelDownloadState]()
  @Published var selectedVariant: ModelVariant = SharedSettings().selectedVariant

  weak var modelLoader: (any ModelLoading)?

  var hasUsableModel: Bool {
    SharedSettings().standaloneSpeechBackend == .audio8 || self.isDownloaded(SharedSettings().selectedVariant)
  }

  var activeModelFolderURL: URL? {
    self.modelFolderURL(for: SharedSettings().selectedVariant)
  }

  var downloadedVariants: Set<ModelVariant> {
    Set(ModelVariant.allCases.filter { self.isDownloaded($0) })
  }

  func state(for variant: ModelVariant) -> ModelDownloadState {
    self.variantStates[variant] ?? .notDownloaded
  }

  func isDownloaded(_ variant: ModelVariant) -> Bool {
    self.state(for: variant) == .downloaded
  }

  func selectVariant(_ variant: ModelVariant) {
    SharedSettings().selectedVariant = variant
    self.selectedVariant = variant
    self.syncHasUsableModel()
  }

  func modelFolderURL(for variant: ModelVariant) -> URL? {
    let dir = ModelStorageManager.directory(for: variant)
    guard ModelStorageManager.isDownloaded(variant) else { return nil }
    if variant.engine == .senseVoice { return dir }

    let fm = FileManager.default
    let targetExtension = variant.engine == .moonshine ? "ort" : "mlmodelc"

    if
      let directContents = try? fm.contentsOfDirectory(at: dir, includingPropertiesForKeys: nil),
      directContents.contains(where: { $0.pathExtension == targetExtension })
    {
      return dir
    }

    guard
      let contents = try? fm.contentsOfDirectory(
        at: dir,
        includingPropertiesForKeys: [.isDirectoryKey],
        options: .skipsHiddenFiles,
      )
    else {
      return nil
    }

    for subdir in contents {
      let isDir = (try? subdir.resourceValues(forKeys: [.isDirectoryKey]).isDirectory) ?? false
      guard isDir else { continue }
      if
        let innerContents = try? fm.contentsOfDirectory(at: subdir, includingPropertiesForKeys: nil),
        innerContents.contains(where: { $0.pathExtension == targetExtension })
      {
        return subdir
      }
    }

    return nil
  }

  func verifyExistingModels() {
    for variant in ModelVariant.allCases {
      self.variantStates[variant] = ModelStorageManager.isDownloaded(variant) ? .downloaded : .notDownloaded
    }
    self.ensureValidSelection()
    self.syncHasUsableModel()
  }

  func syncHasUsableModel() {
    SharedSettings().hasUsableModel = self.hasUsableModel
  }

  func deleteModel(variant: ModelVariant) {
    do {
      try ModelStorageManager.delete(variant)
    } catch {
      DiagnosticLog.write("models: DELETE FAILED \(variant.rawValue): \(error)")
    }
    self.verifyExistingModels()
  }

  private func ensureValidSelection() {
    let settings = SharedSettings()
    let current = settings.selectedVariant
    if self.isDownloaded(current) {
      self.selectedVariant = current
    } else if let local = ModelVariant.allCases.first(where: { self.isDownloaded($0) }) {
      settings.selectedVariant = local
      self.selectedVariant = local
    }
  }
}
