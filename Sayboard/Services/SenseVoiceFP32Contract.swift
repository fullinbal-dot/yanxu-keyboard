import Foundation

/// Shapes in the pinned FP32 model's MIL, not the FP16 model's bucket list.
enum SenseVoiceFP32Contract {
  static let featureDimension = 560
  static let encoderFrames = 1800
  static let queryTokens = 4
  static let minimumAudioSamples = 3200
  static let maximumAudioSamples = 480_000
  static let waveformScale: Float = 32_768
  static let language: Int32 = 0
  static let textNorm: Int32 = 15
  static let blankToken = 0

  struct FramePlan: Equatable, Sendable {
    let featureFrames: Int
    var speechShape: [Int] { [1, SenseVoiceFP32Contract.encoderFrames, SenseVoiceFP32Contract.featureDimension] }
    // The model itself prepends four control tokens and adds four to this length.
    var speechLength: Int32 { Int32(featureFrames) }
    var validLogitFrames: Int { featureFrames + SenseVoiceFP32Contract.queryTokens }

    init(featureFrames: Int) throws {
      guard (1...SenseVoiceFP32Contract.encoderFrames).contains(featureFrames) else {
        throw SenseVoiceFP32Error.invalidFeatureShape
      }
      self.featureFrames = featureFrames
    }
  }

  static func prepareAudio(_ samples: [Float]) throws -> [Float] {
    guard !samples.isEmpty, samples.count <= maximumAudioSamples,
          samples.allSatisfy(\.isFinite) else { throw SenseVoiceFP32Error.invalidAudio }
    guard samples.count < minimumAudioSamples else { return samples }
    // Only cover the preprocessor's 0.2s minimum. Never pad waveform to 108s.
    return samples + [Float](repeating: 0, count: minimumAudioSamples - samples.count)
  }

  static func paddedFeatures(
    plan: FramePlan, value: (Int, Int) -> Float
  ) throws -> [Float] {
    var speech = [Float](repeating: 0, count: encoderFrames * featureDimension)
    for frame in 0..<plan.featureFrames {
      try Task.checkCancellation()
      for dimension in 0..<featureDimension {
        let sample = value(frame, dimension)
        guard sample.isFinite else { throw SenseVoiceFP32Error.nonFiniteFeatures }
        speech[frame * featureDimension + dimension] = sample
      }
    }
    return speech
  }

  /// Same greedy CTC rule as FluidAudio v0.15.5: drop blank 0, collapse repeats,
  /// retain a repeated token when a blank separates it. Ignore padding logits.
  static func greedyTokenIDs(
    availableFrames: Int, vocabularySize: Int, validFrames: Int,
    value: (Int, Int) -> Float
  ) throws -> [Int] {
    guard vocabularySize > 0, validFrames > 0, validFrames <= availableFrames else {
      throw SenseVoiceFP32Error.invalidLogitShape
    }
    var ids: [Int] = []
    var previous = -1
    for frame in 0..<validFrames {
      try Task.checkCancellation()
      var best = 0
      var bestValue = value(frame, 0)
      guard bestValue.isFinite else { throw SenseVoiceFP32Error.nonFiniteLogits }
      for token in 1..<vocabularySize {
        let candidate = value(frame, token)
        guard candidate.isFinite else { throw SenseVoiceFP32Error.nonFiniteLogits }
        if candidate > bestValue {
          bestValue = candidate
          best = token
        }
      }
      if best != blankToken, best != previous { ids.append(best) }
      previous = best
    }
    return ids
  }

  static func cleanTranscript(_ detokenized: String) -> String {
    detokenized.replacingOccurrences(of: "<\\|[^|]*\\|>", with: "", options: .regularExpression)
      .trimmingCharacters(in: .whitespacesAndNewlines)
  }
}

enum SenseVoiceFP32Error: Error, LocalizedError {
  case invalidAudio
  case invalidFeatureShape
  case invalidLogitShape
  case nonFiniteFeatures
  case nonFiniteLogits

  var errorDescription: String? {
    switch self {
    case .invalidAudio: "SenseVoice input must be finite, nonempty and no longer than 30 seconds."
    case .invalidFeatureShape: "SenseVoice preprocessor returned an unsupported feature shape."
    case .invalidLogitShape: "SenseVoice FP32 encoder returned an unsupported CTC shape."
    case .nonFiniteFeatures: "SenseVoice preprocessor returned non-finite features."
    case .nonFiniteLogits: "SenseVoice FP32 encoder returned non-finite logits."
    }
  }
}
