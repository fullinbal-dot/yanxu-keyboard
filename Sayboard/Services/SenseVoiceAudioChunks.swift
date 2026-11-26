import Foundation

enum SenseVoiceAudioChunks {
  static let sampleRate = 16_000
  static let maximumSamples = 30 * sampleRate

  /// FluidAudio v0.15.5 silently truncates feature sequences beyond ~108s.
  /// Bound each inference to 30s instead, cutting near the quietest 20ms window
  /// in its final second. Every sample belongs to exactly one chunk.
  static func ranges(for samples: [Float]) -> [Range<Int>] {
    var ranges: [Range<Int>] = []
    var start = 0
    let window = sampleRate / 50
    while start < samples.count {
      let limit = min(start + maximumSamples, samples.count)
      var end = limit
      if limit < samples.count {
        var quietest = Float.greatestFiniteMagnitude
        for position in stride(from: limit - sampleRate, through: limit - window, by: window) {
          let energy = samples[position..<(position + window)].reduce(Float(0)) { $0 + abs($1) }
          if energy < quietest {
            quietest = energy
            end = position + window / 2
          }
        }
      }
      ranges.append(start..<end)
      start = end
    }
    return ranges
  }

  static func joined(_ parts: [String]) -> String {
    parts.reduce("") { result, part in
      guard !part.isEmpty else { return result }
      let needsSpace = result.unicodeScalars.last.map { $0.isASCII } == true
        && part.unicodeScalars.first.map { $0.isASCII } == true
      return result + (needsSpace ? " " : "") + part
    }
  }
}
