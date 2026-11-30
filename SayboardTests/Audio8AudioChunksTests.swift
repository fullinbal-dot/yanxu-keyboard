import Foundation
import Testing

@Suite("Audio8 complete audio coverage")
struct Audio8AudioChunksTests {
  @Test
  func `empty audio produces no ranges`() {
    #expect(Audio8AudioChunks.ranges(for: []).isEmpty)
  }

  @Test(arguments: [1, 3999, 4000, 240000, 240001, 480000, 1600000])
  func `all samples are covered once and chunks stay under sixteen seconds`(count: Int) {
    let samples = [Float](repeating: 0.1, count: count)
    let ranges = Audio8AudioChunks.ranges(for: samples)
    #expect(ranges.first?.lowerBound == 0)
    #expect(ranges.last?.upperBound == count)
    #expect(ranges.reduce(0) { $0 + $1.count } == count)
    #expect(ranges.allSatisfy { !$0.isEmpty && $0.count <= 16 * 16000 })
    for (left, right) in zip(ranges, ranges.dropFirst()) {
      #expect(left.upperBound == right.lowerBound)
    }
  }

  @Test
  func `one sample recording is kept for sdk minimum padding`() {
    #expect(Audio8AudioChunks.ranges(for: [0.25]) == [0..<1])
  }

  @Test
  func `short final tail joins the preceding range`() {
    let count = 15 * 16000 + 10
    let ranges = Audio8AudioChunks.ranges(for: [Float](repeating: 0, count: count))
    #expect(ranges == [0..<count])
  }
}
