
import Foundation

enum DictationOutcome: String, Sendable {
  case noSpeech

  case engineFailed
  case sessionPrepared
  case originalInserted
}
