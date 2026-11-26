import CryptoKit
import Foundation

/// Local imported files from the reviewed FluidInference CoreML snapshot.
/// The repository URL records provenance only; this type performs no requests.
enum SenseVoiceArtifacts {
  static let revision = "74bdbe74b2258f25b5400db72f6cbfbef7c74ded"
  static let repository = "https://huggingface.co/FluidInference/sensevoice-small-coreml"
  static let receiptName = ".sensevoice-verified-revision"

  struct Artifact: Sendable {
    let path: String
    let size: Int64
    let sha256: String

  }

  // LFS SHA256 values come from the pinned Hub tree. SHA256 for regular Git
  // files was calculated from that same revision. README retains model provenance
  // and the upstream license link alongside the downloaded weights.
  static let files: [Artifact] = [
    Artifact(path: "SenseVoicePreprocessor.mlmodelc/analytics/coremldata.bin", size: 243,
             sha256: "5bdb0b132e48c7e852ec18eeba7e217b6cb7153e6a939ce76b5ed17242e956dd"),
    Artifact(path: "SenseVoicePreprocessor.mlmodelc/coremldata.bin", size: 330,
             sha256: "e64cc73b2a9b01bad799a23874bc20dba3cf3342c23e3f60012c3e884f682944"),
    Artifact(path: "SenseVoicePreprocessor.mlmodelc/model.mil", size: 15_008,
             sha256: "1b9b18be0a35b11165269b1ca071a30af736deb314d8bd82d9540c769137a70e"),
    Artifact(path: "SenseVoicePreprocessor.mlmodelc/weights/weight.bin", size: 3_037_504,
             sha256: "69c630a115da5e4db36ec41662f0b776c0ef33ec6776d86f8cdaaba022518396"),
    Artifact(path: "SenseVoiceSmall_fp32.mlmodelc/analytics/coremldata.bin", size: 243,
             sha256: "09bdfe5eee1fd3cc70fc39e1e144ede5118e138c3c2dd52a2822d0d72fbb91f8"),
    Artifact(path: "SenseVoiceSmall_fp32.mlmodelc/coremldata.bin", size: 396,
             sha256: "ba5a1b5d9bf9b1b85ef2d1f69717e1f4424cc72e7316fc3edb0b604e449f9919"),
    Artifact(path: "SenseVoiceSmall_fp32.mlmodelc/model.mil", size: 915_059,
             sha256: "4569b5ac67d69a50b993c1d3918e6d569f2d22b3a129653cc4e6c8f0c270cc9e"),
    Artifact(path: "SenseVoiceSmall_fp32.mlmodelc/weights/weight.bin", size: 940_100_992,
             sha256: "62919f3a37419a1e4ede3763d6efcf2ae9ed320e6bd9fb4a37d2b15ef891b92d"),
    Artifact(path: "vocab.json", size: 352_064,
             sha256: "a2594fc1474e78973149cba8cd1f603ebed8c39c7decb470631f66e70ce58e97"),
    Artifact(path: "README.md", size: 5_610,
             sha256: "516a8f6638e3a97499ab56d4e628ef9c7bf6a350f9ae21ea58c88aa8ee650335"),
  ]

  static var totalBytes: Int64 { files.reduce(0) { $0 + $1.size } }
  static var peakDiskBytes: Int64 { totalBytes + (files.map(\.size).max() ?? 0) }

  static func isComplete(at directory: URL) -> Bool {
    guard (try? String(contentsOf: directory.appendingPathComponent(receiptName), encoding: .utf8)) == revision else {
      return false
    }
    return files.allSatisfy { artifact in
      let values = try? directory.appendingPathComponent(artifact.path)
        .resourceValues(forKeys: [.fileSizeKey, .isRegularFileKey, .isSymbolicLinkKey])
      return values?.isRegularFile == true && values?.isSymbolicLink != true
        && values?.fileSize.map { Int64($0) } == artifact.size
    }
  }

  static func verify(_ artifact: Artifact, at url: URL) throws {
    let values = try url.resourceValues(forKeys: [.fileSizeKey, .isRegularFileKey, .isSymbolicLinkKey])
    guard values.isRegularFile == true, values.isSymbolicLink != true,
          values.fileSize.map({ Int64($0) }) == artifact.size
    else { throw SenseVoiceDownloadError.integrityMismatch }
    let handle = try FileHandle(forReadingFrom: url)
    defer { try? handle.close() }
    var hasher = SHA256()
    while let data = try handle.read(upToCount: 1_048_576), !data.isEmpty {
      try Task.checkCancellation()
      hasher.update(data: data)
    }
    let digest = hasher.finalize().map { String(format: "%02x", $0) }.joined()
    guard digest == artifact.sha256 else { throw SenseVoiceDownloadError.integrityMismatch }
  }

}

// Existing local integrity-error identity; no downloader depends on this type.
enum SenseVoiceDownloadError: Error {
  case integrityMismatch
}
