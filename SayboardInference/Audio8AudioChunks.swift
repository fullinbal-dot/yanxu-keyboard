import Foundation

/// Contiguous 16 kHz ranges: every original sample belongs to exactly one chunk.
enum Audio8AudioChunks {
  static let sampleRate = 16_000
  static let targetSamples = 15 * sampleRate
  static let minimumSamples = sampleRate / 4

  static func ranges(for samples: [Float]) -> [Range<Int>] {
    var ranges: [Range<Int>] = []
    var start = 0
    let window = sampleRate / 50
    while start < samples.count {
      let limit = min(start + targetSamples, samples.count)
      var end = limit
      if limit < samples.count {
        var quietest = Double.infinity
        // Prefer the latest equally quiet window, close to the 15-second limit.
        for position in stride(from: limit - sampleRate, through: limit - window, by: window) {
          let energy = samples[position..<(position + window)].reduce(0.0) { $0 + Double(abs($1)) }
          if energy <= quietest {
            quietest = energy
            end = position + window / 2
          }
        }
      }
      ranges.append(start..<end)
      start = end
    }
    // A cut close to the end can otherwise create a fraction-of-a-second
    // inference. Append that contiguous tail to its predecessor instead; the
    // resulting final chunk is at most 16 s, safely below the SDK's 30 s cap.
    if ranges.count > 1, let tail = ranges.last, tail.count <= sampleRate {
      let previous = ranges[ranges.count - 2]
      ranges[ranges.count - 2] = previous.lowerBound..<tail.upperBound
      ranges.removeLast()
    }
    return ranges
  }
}
