import Foundation

struct DictationTranscript: Codable, Sendable {
  let text: String
  let requestID: String?
}
