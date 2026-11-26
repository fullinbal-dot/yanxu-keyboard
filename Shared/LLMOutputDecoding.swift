import Foundation

/// Token pieces may end inside a Chinese UTF-8 character. Decode only after
/// assembling all pieces, and never accept a truncated/cancelled generation.
enum LLMOutputDecoding {
  static func completeText(bytes: [UInt8], reachedEnd: Bool) -> String? {
    guard reachedEnd, let text = String(bytes: bytes, encoding: .utf8) else { return nil }
    let trimmed = text.trimmingCharacters(in: .whitespacesAndNewlines)
    return trimmed.isEmpty ? nil : trimmed
  }
}
