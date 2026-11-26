import Foundation
import Testing

@Suite("Local SenseVoice safety")
struct SenseVoiceTests {
  @Test
  func `long speech is completely covered without exceeding encoder limit`() {
    let samples = [Float](repeating: 0.1, count: 125 * 16_000)
    let ranges = SenseVoiceAudioChunks.ranges(for: samples)
    #expect(ranges.count > 1)
    #expect(ranges.first?.lowerBound == 0)
    #expect(ranges.last?.upperBound == samples.count)
    #expect(ranges.allSatisfy { !$0.isEmpty && $0.count <= SenseVoiceAudioChunks.maximumSamples })
    for pair in zip(ranges, ranges.dropFirst()) { #expect(pair.0.upperBound == pair.1.lowerBound) }
  }

  @Test
  func `chunk boundaries prefer quiet audio`() {
    var samples = [Float](repeating: 1, count: 31 * 16_000)
    let pause = (29 * 16_000 + 3_200)..<(29 * 16_000 + 4_800)
    samples.replaceSubrange(pause, with: repeatElement(Float(0), count: pause.count))
    #expect(pause.contains(SenseVoiceAudioChunks.ranges(for: samples)[0].upperBound))
    #expect(SenseVoiceAudioChunks.joined(["你好", "世界"]) == "你好世界")
    #expect(SenseVoiceAudioChunks.joined(["hello", "world"]) == "hello world")
  }

  @Test
  func `same size corrupt artifact fails digest validation`() throws {
    let directory = FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString)
    try FileManager.default.createDirectory(at: directory, withIntermediateDirectories: true)
    defer { try? FileManager.default.removeItem(at: directory) }
    let file = directory.appendingPathComponent("test.bin")
    let artifact = SenseVoiceArtifacts.Artifact(path: "test.bin", size: 3,
      sha256: "ba7816bf8f01cfea414140de5dae2223b00361a396177a9cb410ff61f20015ad")
    try Data("abc".utf8).write(to: file)
    try SenseVoiceArtifacts.verify(artifact, at: file)
    try Data("abd".utf8).write(to: file)
    #expect(throws: SenseVoiceDownloadError.self) { try SenseVoiceArtifacts.verify(artifact, at: file) }
    // A directory or partial download never counts as an installed model.
    #expect(!SenseVoiceArtifacts.isComplete(at: directory))
  }

  @Test
  func `cpu model avoids background neural engine and advertises only upstream languages`() {
    #expect(!ModelVariant.senseVoiceSmall.specializesForNeuralEngine(neuralEngineBlocked: false))
    #expect(ModelVariant.senseVoiceSmall.supportedLanguages == ["zh", "yue", "en", "ja", "ko"])
    #expect(!ModelVariant.senseVoiceSmall.supportsLanguageSelection)
  }
}
