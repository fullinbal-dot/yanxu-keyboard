import Foundation

enum DictationDelivery {
  struct Output: Equatable, Sendable {
    let text: String
    let usedOriginal: Bool
  }

  static func resolve(original: String, cleaned: String?) -> Output? {
    guard !original.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty else { return nil }
    if let cleaned, !cleaned.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty {
      return Output(text: cleaned, usedOriginal: false)
    }
    return Output(text: original, usedOriginal: true)
  }
}
