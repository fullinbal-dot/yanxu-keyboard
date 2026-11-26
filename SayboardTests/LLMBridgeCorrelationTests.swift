import Foundation
import Testing
#if SWIFT_PACKAGE
@testable import DictationCore
#else
@testable import Sayboard
#endif

@Suite("Dictation request and response correlation", .serialized)
struct LLMBridgeCorrelationTests {
  @Test func oldRequestFormatStillDecodes() throws {
    let original = LLMRequest(text: "本次文字", action: .removeRedundancy, customPromptId: nil, language: "zh")
    let decoded = try JSONDecoder().decode(LLMRequest.self, from: JSONEncoder().encode(original))
    #expect(decoded.requestID == nil)
    #expect(decoded.isAutomaticDictation == nil)
  }

  @Test func newRequestsRoundTripAndRejectOldResponses() throws {
    let request = LLMRequest(text: "本次文字", action: .removeRedundancy, customPromptId: nil,
      language: "zh", requestID: UUID(), isAutomaticDictation: true)
    let decoded = try JSONDecoder().decode(LLMRequest.self, from: JSONEncoder().encode(request))
    #expect(decoded.requestID == request.requestID)
    #expect(decoded.isAutomaticDictation == true)
    #expect(LLMResponse(requestID: request.requestID, text: "本次文字。", failure: nil).matches(decoded))
    #expect(!LLMResponse(requestID: UUID(), text: "上一段。", failure: nil).matches(decoded))
    #expect(!LLMResponse(requestID: nil, text: "旧格式。", failure: nil).matches(decoded))
  }

  @Test func finishedRecordingIsEligibleWithoutAMutableASRSessionToken() throws {
    let request = LLMRequest(text: "录音已停止，本次整理仍有效", action: .removeRedundancy,
      customPromptId: nil, language: "zh", requestID: UUID(), isAutomaticDictation: true)
    let data = try JSONEncoder().encode(request)
    let object = try #require(JSONSerialization.jsonObject(with: data) as? [String: Any])
    #expect(object["dictationSessionToken"] == nil)
    #expect(try JSONDecoder().decode(LLMRequest.self, from: data).canStartProcessing)
    let uncorrelated = LLMRequest(text: request.text, action: .removeRedundancy,
      customPromptId: nil, language: "zh")
    #expect(!uncorrelated.canStartProcessing)
    let empty = LLMRequest(text: " \n", action: .removeRedundancy,
      customPromptId: nil, language: "zh", requestID: UUID())
    #expect(!empty.canStartProcessing)
  }

  #if SWIFT_PACKAGE
  @Test func timeoutAndReplacementPreventLatePublication() {
    defer { LLMBridge.clearRequest(); LLMBridge.clearResult() }
    let first = LLMRequest(text: "第一段", action: .removeRedundancy, customPromptId: nil,
      language: "zh", requestID: UUID(), isAutomaticDictation: true)
    let second = LLMRequest(text: "第二段", action: .removeRedundancy, customPromptId: nil,
      language: "zh", requestID: UUID(), isAutomaticDictation: true)
    #expect(LLMBridge.writeRequest(first))
    LLMBridge.clearRequest(matching: first.requestID)
    #expect(!LLMBridge.writeResult("迟到的第一段", requestID: first.requestID))
    #expect(LLMBridge.writeRequest(second))
    LLMBridge.clearRequest(matching: first.requestID)
    #expect(LLMBridge.readRequest()?.requestID == second.requestID)
    #expect(!LLMBridge.writeFailure(.timedOut, requestID: first.requestID))
    #expect(LLMBridge.writeFailure(.unsafeResult, requestID: second.requestID))
    #expect(LLMBridge.readResponse()?.failure == .unsafeResult)
    #expect(LLMBridge.writeResult("第二段。", requestID: second.requestID))
    #expect(LLMBridge.readResult() == "第二段。")
  }
  @Test func backupExclusionMatchesPlatformResourceSupport() throws {
    defer { LLMBridge.clearRequest(); LLMBridge.clearResult() }
    let request = LLMRequest(text: "只在设备临时传递", action: .removeRedundancy,
      customPromptId: nil, language: "zh", requestID: UUID(), isAutomaticDictation: true)
    #expect(LLMBridge.writeRequest(request))
    #expect(LLMBridge.writeResult("只在设备临时传递。", requestID: request.requestID))
    let container = try #require(AppGroup.containerURL)
    // macOS may ignore this resource key inside its already-excluded temporary
    // directory. Compare with the same API on a control file; only a successful
    // true round-trip proves the flag itself on this host. iOS still needs a
    // device check in the real App Group container.
    var control = container.appendingPathComponent("backup-resource-control.txt")
    try Data("control".utf8).write(to: control)
    defer { try? FileManager.default.removeItem(at: control) }
    var excluded = URLResourceValues()
    excluded.isExcludedFromBackup = true
    try control.setResourceValues(excluded)
    let platformValue = try URL(fileURLWithPath: control.path)
      .resourceValues(forKeys: [.isExcludedFromBackupKey]).isExcludedFromBackup
    for name in ["llm_request.json", "llm_response.json"] {
      let file = container.appendingPathComponent(name)
      let values = try file.resourceValues(forKeys: [.isExcludedFromBackupKey])
      #expect(values.isExcludedFromBackup == platformValue)
    }
  }

  @Test func expiredPayloadsAreRemovedWithoutTouchingOtherFiles() throws {
    defer { LLMBridge.clearRequest(); LLMBridge.clearResult() }
    let container = try #require(AppGroup.containerURL)
    let unrelated = container.appendingPathComponent("unrelated-retained-test.txt")
    try Data("keep".utf8).write(to: unrelated)
    defer { try? FileManager.default.removeItem(at: unrelated) }
    let request = LLMRequest(text: "过期内容", action: .removeRedundancy,
      customPromptId: nil, language: "zh", requestID: UUID(), isAutomaticDictation: true)
    #expect(LLMBridge.writeRequest(request))
    #expect(LLMBridge.writeResult("过期内容。", requestID: request.requestID))
    for name in ["llm_request.json", "llm_response.json"] {
      try FileManager.default.setAttributes([.modificationDate: Date(timeIntervalSinceNow: -301)],
        ofItemAtPath: container.appendingPathComponent(name).path)
    }
    #expect(LLMBridge.readRequest() == nil)
    #expect(LLMBridge.readResponse() == nil)
    #expect(!FileManager.default.fileExists(atPath: container.appendingPathComponent("llm_request.json").path))
    #expect(!FileManager.default.fileExists(atPath: container.appendingPathComponent("llm_response.json").path))
    #expect(try String(contentsOf: unrelated, encoding: .utf8) == "keep")
  }
  #endif
}
