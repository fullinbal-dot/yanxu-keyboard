import AVFoundation
import AudioToolbox
import Foundation

struct StandaloneInferenceReply: Sendable {
  let phase: String
  let text: String?
  let original: String?
  let error: String?

  init(_ payload: [AnyHashable: Any]) {
    phase = payload["phase"] as? String ?? "failed"
    text = payload["text"] as? String
    original = payload["original"] as? String
    error = payload["error"] as? String
  }
}

/// A keyboard hosts the local model worker without starting an audio engine.
final class StandaloneInferenceClient: @unchecked Sendable {
  private let queue = DispatchQueue(label: "org.yanxu.logos.worker-client")
  private var unit: AVAudioUnit?
  private var channel: (any AUMessageChannel)?
  private var currentID: String?

  func prepare() {
    queue.async { [self] in
      DiagnosticLog.write("standalone/kb: worker prepared=\(connect())")
    }
  }

  func begin(id: UUID, completion: @escaping @MainActor @Sendable (Bool) -> Void) {
    queue.async { [self] in
      currentID = id.uuidString
      let reply = connect() ? send("begin", id: id.uuidString) : nil
      let accepted = reply != nil && reply?["phase"] as? String != "failed"
      DispatchQueue.main.async { completion(accepted) }
    }
  }

  func append(id: UUID, audio: Data, sampleRate: Double) {
    queue.async { [self] in
      guard currentID == id.uuidString else { return }
      _ = send("audio", id: id.uuidString, payload: ["audio": audio, "sampleRate": sampleRate])
    }
  }

  func finish(id: UUID, completion: @escaping @MainActor @Sendable (StandaloneInferenceReply) -> Void) {
    queue.async { [self] in
      guard currentID == id.uuidString else { return }
      guard send("finish", id: id.uuidString) != nil else {
        DispatchQueue.main.async { completion(StandaloneInferenceReply(["phase": "failed"])) }
        return
      }
      poll(id: id.uuidString, deadline: Date().addingTimeInterval(60), previousPhase: nil,
        lastOriginal: nil, completion: completion)
    }
  }

  func cancel(id: UUID?) {
    queue.async { [self] in
      guard let id, currentID == id.uuidString else { return }
      currentID = nil
      _ = send("cancel", id: id.uuidString)
    }
  }

  func release() {
    queue.async { [self] in
      if let id = currentID { _ = send("cancel", id: id) }
      currentID = nil
      _ = send("release", id: nil)
      channel = nil
      unit = nil
    }
  }

  private func poll(id: String, deadline: Date, previousPhase: String?, lastOriginal: String?,
    completion: @escaping @MainActor @Sendable (StandaloneInferenceReply) -> Void) {
    guard currentID == id else { return }
    guard Date() < deadline, let payload = send("poll", id: id) else {
      currentID = nil
      let reply = StandaloneInferenceReply(["phase": "failed", "original": lastOriginal ?? "",
        "error": "workerUnavailable"])
      DispatchQueue.main.async { completion(reply) }
      return
    }
    let reply = StandaloneInferenceReply(payload)
    let original = reply.original ?? lastOriginal
    if reply.phase != previousPhase || ["done", "failed"].contains(reply.phase) {
      DispatchQueue.main.async { completion(reply) }
    }
    if ["done", "failed"].contains(reply.phase) { currentID = nil; return }
    queue.asyncAfter(deadline: .now() + 0.1) { [self] in
      poll(id: id, deadline: deadline, previousPhase: reply.phase, lastOriginal: original, completion: completion)
    }
  }

  private func send(_ command: String, id: String?, payload: [AnyHashable: Any] = [:]) -> [AnyHashable: Any]? {
    var message = payload
    message["command"] = command
    if let id { message["requestID"] = id }
    return channel?.callAudioUnit?(message)
  }

  private func connect() -> Bool {
    if channel != nil { return true }
    let description = AudioComponentDescription(componentType: fourCC("aufx"),
      componentSubType: fourCC("lgas"), componentManufacturer: fourCC("FlxL"),
      componentFlags: 0, componentFlagsMask: 0)
    let deadline = Date().addingTimeInterval(2)
    while AVAudioUnitComponentManager.shared().components(matching: description).isEmpty {
      if Date() >= deadline {
        DiagnosticLog.write("standalone/kb: component discovery timed out")
        return false
      }
      Thread.sleep(forTimeInterval: 0.02)
    }
    let semaphore = DispatchSemaphore(value: 0)
    nonisolated(unsafe) var created: AVAudioUnit?
    AVAudioUnit.instantiate(with: description, options: [.loadOutOfProcess]) { result, error in
      created = result
      if let error { DiagnosticLog.write("standalone/kb: AU instantiate error=\(error.localizedDescription)") }
      semaphore.signal()
    }
    guard semaphore.wait(timeout: .now() + 10) == .success, let created else { return false }
    unit = created
    channel = created.auAudioUnit.messageChannel(for: "LogosInference")
    return channel != nil
  }

  private func fourCC(_ string: String) -> OSType {
    string.utf8.reduce(0) { ($0 << 8) | OSType($1) }
  }
}
