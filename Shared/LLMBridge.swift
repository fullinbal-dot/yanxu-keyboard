import Foundation

struct LLMRequest: Codable, Sendable {
  let text: String
  let action: LLMAction
  let customPromptId: UUID?
  let language: String?
  // Optional so requests from the previous app version can still be decoded.
  let requestID: UUID?
  let isAutomaticDictation: Bool?

  /// A completed recording is authorized by its private bridge payload and UUID.
  /// Its mutable ASR session token may already have been cleared by stopRecording.
  var canStartProcessing: Bool {
    self.requestID != nil && !self.text.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty
  }

  init(text: String, action: LLMAction, customPromptId: UUID?, language: String?,
       requestID: UUID? = nil, isAutomaticDictation: Bool? = nil) {
    self.text = text
    self.action = action
    self.customPromptId = customPromptId
    self.language = language
    self.requestID = requestID
    self.isAutomaticDictation = isAutomaticDictation
  }
}

enum LLMProcessingFailure: String, Codable, Sendable {
  case modelUnavailable, inferenceFailed, unsafeResult, backgroundExpired, timedOut, busy
}

struct LLMResponse: Codable, Sendable {
  let requestID: UUID?
  let text: String?
  let failure: LLMProcessingFailure?

  func matches(_ request: LLMRequest) -> Bool {
    self.requestID == request.requestID
  }
}

struct LLMBridge: Sendable {

  @discardableResult
  static func writeRequest(_ request: LLMRequest) -> Bool {
    self.write(request, to: self.requestFileURL)
  }

  static func readRequest() -> LLMRequest? {
    self.read(LLMRequest.self, from: self.requestFileURL)
  }

  @discardableResult
  static func writeResult(_ text: String, requestID: UUID? = nil) -> Bool {
    self.publish(LLMResponse(requestID: requestID, text: text, failure: nil))
  }

  @discardableResult
  static func writeFailure(_ failure: LLMProcessingFailure, requestID: UUID?) -> Bool {
    self.publish(LLMResponse(requestID: requestID, text: nil, failure: failure))
  }

  static func readResponse() -> LLMResponse? {
    self.read(LLMResponse.self, from: self.responseFileURL)
  }

  static func readResult() -> String? {
    self.readResponse()?.text
  }

  static func clearRequest() {
    self.remove(self.requestFileURL)
  }

  static func clearRequest(matching requestID: UUID?) {
    guard let request = self.readRequest(), request.requestID == requestID else { return }
    self.clearRequest()
  }

  static func clearResult() {
    self.remove(self.responseFileURL)
    // Discard the old, uncorrelated format; never insert a previous session's text.
    self.remove(AppGroup.containerURL?.appendingPathComponent("llm_result.txt"))
  }

  private static func publish(_ response: LLMResponse) -> Bool {
    // Timeout/cancellation removes the request. A later inference must not revive it.
    guard let request = self.readRequest(), response.matches(request) else { return false }
    return self.write(response, to: self.responseFileURL)
  }

  private static func write<T: Encodable>(_ value: T, to url: URL?) -> Bool {
    guard let url else { return false }
    var didWrite = false
    do {
      let data = try JSONEncoder().encode(value)
      try data.write(to: url, options: [.atomic, .completeFileProtectionUnlessOpen])
      didWrite = true
      var values = URLResourceValues()
      values.isExcludedFromBackup = true
      var fileURL = url
      try fileURL.setResourceValues(values)
      return true
    } catch {
      if didWrite { self.remove(url) }
      return false
    }
  }

  private static func read<T: Decodable>(_ type: T.Type, from url: URL?) -> T? {
    guard let url,
          let values = try? url.resourceValues(forKeys: [.contentModificationDateKey]),
          let modifiedAt = values.contentModificationDate else { return nil }
    if Date().timeIntervalSince(modifiedAt) > self.timeToLiveSeconds {
      // This bridge owns only these exact files. Never scan or clean the group.
      self.remove(url)
      return nil
    }
    guard let data = try? Data(contentsOf: url) else { return nil }
    return try? JSONDecoder().decode(type, from: data)
  }

  private static func remove(_ url: URL?) {
    guard let url else { return }
    try? FileManager.default.removeItem(at: url)
  }

  private static let timeToLiveSeconds: TimeInterval = 5 * 60

  private static var requestFileURL: URL? {
    AppGroup.containerURL?.appendingPathComponent("llm_request.json")
  }

  private static var responseFileURL: URL? {
    AppGroup.containerURL?.appendingPathComponent("llm_response.json")
  }
}
