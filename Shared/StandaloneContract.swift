import AudioToolbox
import Foundation

enum StandaloneContract {
  static let channelName = "LogosInference"
  static let componentName = "Logos: Local Inference"
  static let componentDescription = AudioComponentDescription(
    componentType: 0x61756678, componentSubType: 0x6C676173,
    componentManufacturer: 0x596E5875, componentFlags: 0, componentFlagsMask: 0)

  enum Command: String, Sendable { case begin, audio, finish, poll, cancel, release, ping }
  enum Phase: String, Sendable { case ready, recording, recognizing, polishing, done, failed }

  enum Key {
    static let command = "command"
    static let requestID = "requestID"
    static let audio = "audio"
    static let sampleRate = "sampleRate"
    static let phase = "phase"
    static let text = "text"
    static let original = "original"
    static let error = "error"
  }
}
