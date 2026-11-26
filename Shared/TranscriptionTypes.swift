import Foundation

enum ModelLoadState: Equatable, Sendable {
  case unloaded
  case loading
  case loaded
  case error(String)
}

struct TranscriptionOutput: Sendable {
  let text: String
  let firstWordStart: Float?
  let lastWordEnd: Float?
}

enum TranscriptionResult: Sendable {
  case text(TranscriptionOutput)
  case noSpeech
  case failed(String)
}
