import Foundation
import Testing

@Suite("Pinned SenseVoice FP32 input and CTC contract")
struct SenseVoiceFP32ContractTests {
  @Test
  func `short features use fixed 1800 padding with their real length`() throws {
    let plan = try SenseVoiceFP32Contract.FramePlan(featureFrames: 128)
    #expect(plan.speechShape == [1, 1800, 560])
    #expect(plan.speechLength == 128)
    #expect(plan.validLogitFrames == 132)
    #expect(SenseVoiceFP32Contract.language == 0)
    #expect(SenseVoiceFP32Contract.textNorm == 15)
  }

  @Test
  func `feature padding preserves every feature and zero fills only the tail`() throws {
    let plan = try SenseVoiceFP32Contract.FramePlan(featureFrames: 2)
    let padded = try SenseVoiceFP32Contract.paddedFeatures(plan: plan) { frame, dimension in
      Float(frame * 560 + dimension + 1)
    }
    #expect(padded.count == 1800 * 560)
    #expect(Array(padded.prefix(1120)) == (1...1120).map(Float.init))
    #expect(padded.dropFirst(1120).allSatisfy { $0 == 0 })
  }

  @Test
  func `features outside the fixed model capacity fail without truncation`() throws {
    #expect(throws: SenseVoiceFP32Error.self) { try SenseVoiceFP32Contract.FramePlan(featureFrames: 0) }
    #expect(throws: SenseVoiceFP32Error.self) { try SenseVoiceFP32Contract.FramePlan(featureFrames: 1801) }
    let maximum = try SenseVoiceFP32Contract.FramePlan(featureFrames: 1800)
    #expect(maximum.speechLength == 1800)
    #expect(maximum.validLogitFrames == 1804)
  }

  @Test
  func `a short tail is padded only to the preprocessing minimum`() throws {
    let samples = [Float](repeating: 0.25, count: 1600)
    let padded = try SenseVoiceFP32Contract.prepareAudio(samples)
    #expect(padded.count == 3200)
    #expect(Array(padded.prefix(1600)) == samples)
    #expect(padded.dropFirst(1600).allSatisfy { $0 == 0 })
    let regular = [Float](repeating: 0.1, count: 4800)
    #expect(try SenseVoiceFP32Contract.prepareAudio(regular) == regular)
  }

  @Test
  func `empty nonfinite and overlong raw audio are rejected`() {
    #expect(throws: SenseVoiceFP32Error.self) { try SenseVoiceFP32Contract.prepareAudio([]) }
    #expect(throws: SenseVoiceFP32Error.self) { try SenseVoiceFP32Contract.prepareAudio([.nan]) }
    #expect(throws: SenseVoiceFP32Error.self) {
      try SenseVoiceFP32Contract.prepareAudio([Float](repeating: 0, count: 480_001))
    }
  }

  @Test
  func `greedy CTC ignores padded output and preserves blank separated repeats`() throws {
    let winners = [1, 1, 0, 1, 2, 2, 0, 3]
    let ids = try SenseVoiceFP32Contract.greedyTokenIDs(
      availableFrames: winners.count, vocabularySize: 4, validFrames: 6
    ) { frame, token in
      token == winners[frame] ? 5 : -5
    }
    #expect(ids == [1, 1, 2])
  }

  @Test
  func `CTC keeps control frames for upstream metadata removal and breaks ties like upstream`() throws {
    let winners = [1, 2, 3, 4, 5, 0, 5]
    let ids = try SenseVoiceFP32Contract.greedyTokenIDs(
      availableFrames: 7, vocabularySize: 6, validFrames: 7
    ) { frame, token in token == winners[frame] ? 1 : 0 }
    #expect(ids == [1, 2, 3, 4, 5, 5])
    let tied = try SenseVoiceFP32Contract.greedyTokenIDs(
      availableFrames: 1, vocabularySize: 3, validFrames: 1
    ) { _, _ in 1 }
    #expect(tied.isEmpty)
    #expect(SenseVoiceFP32Contract.cleanTranscript("<|zh|><|NEUTRAL|><|Speech|><|woitn|>你好 world") == "你好 world")
  }

  @Test
  func `invalid encoder output and NaN do not become fabricated transcripts`() {
    #expect(throws: SenseVoiceFP32Error.self) {
      try SenseVoiceFP32Contract.greedyTokenIDs(availableFrames: 4, vocabularySize: 3, validFrames: 5) { _, _ in 0 }
    }
    #expect(throws: SenseVoiceFP32Error.self) {
      try SenseVoiceFP32Contract.greedyTokenIDs(availableFrames: 4, vocabularySize: 3, validFrames: 4) { _, _ in .nan }
    }
  }

  @Test
  func `cancelled decoding stops before emitting token IDs`() async {
    let task = Task {
      withUnsafeCurrentTask { $0?.cancel() }
      return try SenseVoiceFP32Contract.greedyTokenIDs(
        availableFrames: 4, vocabularySize: 3, validFrames: 4
      ) { _, _ in 0 }
    }
    do {
      _ = try await task.value
      Issue.record("Cancelled CTC decoding unexpectedly completed")
    } catch {
      #expect(error is CancellationError)
    }
  }
}
