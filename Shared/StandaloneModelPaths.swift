import Foundation

enum StandaloneModelPaths {
  static var root: URL? {
    AppGroup.containerURL?.appendingPathComponent("Library/Application Support/StandaloneModels", isDirectory: true)
  }

  static var speechModel: URL? {
    self.root?.appendingPathComponent("sensevoice-small-fp32", isDirectory: true)
  }

  static func textModel(for variant: LLMModelVariant) -> URL? {
    let name: String
    switch variant {
    case .qwen35Small: name = "qwen3.5-0.8b-q4_k_m.gguf"
    case .qwen35Large: name = "qwen3.5-2b-q5_k_m.gguf"
    default: return nil
    }
    return self.root?.appendingPathComponent(variant.rawValue, isDirectory: true)
      .appendingPathComponent(name)
  }

  static func ensureRootExists() {
    guard let root = self.root else { return }
    let names = ["sensevoice-small-fp32", "qwen35-0.8b-q4km", "qwen35-2b-q5km"]
    do {
      for name in names {
        try FileManager.default.createDirectory(at: root.appendingPathComponent(name, isDirectory: true),
          withIntermediateDirectories: true,
          attributes: [.protectionKey: FileProtectionType.completeUntilFirstUserAuthentication])
      }
      var excludedRoot = root
      var values = URLResourceValues()
      values.isExcludedFromBackup = true
      try excludedRoot.setResourceValues(values)
    } catch {
      DiagnosticLog.write("standalone: model directory preparation failed")
    }
  }
}
