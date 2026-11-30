import Foundation

enum StandaloneSpeechBackend: String, CaseIterable, Sendable {
  case audio8
  case senseVoice
}

extension SharedSettings {
  /// Audio8 is the default; selecting an ASR backend does not change text-cleanup settings.
  var standaloneSpeechBackend: StandaloneSpeechBackend {
    get { self.defaults.string(forKey: "standaloneSpeechBackend").flatMap(StandaloneSpeechBackend.init(rawValue:)) ?? .audio8 }
    nonmutating set { self.defaults.set(newValue.rawValue, forKey: "standaloneSpeechBackend") }
  }
}
