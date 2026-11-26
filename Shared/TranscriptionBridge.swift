import Foundation

struct TranscriptionBridge: Sendable {

  static func writeTranscription(_ text: String, requestID: String? = nil) {
    guard var url = transcriptionFileURL else {
      return
    }
    do {
      let response = DictationTranscript(text: text, requestID: requestID)
      try JSONEncoder().encode(response).write(to: url, options: [.atomic, .completeFileProtectionUnlessOpen])
      var values = URLResourceValues()
      values.isExcludedFromBackup = true
      try url.setResourceValues(values)
      DiagnosticLog.write("bridge: wrote \(text.count) chars")
    } catch {
      try? FileManager.default.removeItem(at: url)
      DiagnosticLog.write("bridge: WRITE FAILED: \(error.localizedDescription)")
      return
    }
    self.postDarwinNotification(DarwinNotificationName.transcriptionReady)
  }

  static func readTranscription() -> String? {
    self.readResponse()?.text
  }

  static func readResponse() -> DictationTranscript? {
    guard let url = transcriptionFileURL else {
      return nil
    }
    do {
      let values = try url.resourceValues(forKeys: [.contentModificationDateKey])
      guard let modified = values.contentModificationDate,
            Date().timeIntervalSince(modified) >= 0,
            Date().timeIntervalSince(modified) <= 300 else {
        self.clearTranscription()
        return nil
      }
      let response = try JSONDecoder().decode(DictationTranscript.self, from: Data(contentsOf: url))
      DiagnosticLog.write("bridge: read \(response.text.count) chars")
      return response
    } catch {
      DiagnosticLog.write("bridge: READ FAILED: \(error.localizedDescription)")
      return nil
    }
  }

  static func clearTranscription() {
    guard let url = transcriptionFileURL else { return }
    try? FileManager.default.removeItem(at: url)
  }

  static func postDarwinNotification(_ name: String) {
    let center = CFNotificationCenterGetDarwinNotifyCenter()
    CFNotificationCenterPostNotification(center, CFNotificationName(name as CFString), nil, nil, true)
  }

  static func observeDarwinNotification(_ name: String, callback: @escaping () -> Void) -> DarwinNotificationObserver {
    DarwinNotificationObserver(name: name, callback: callback)
  }

  private static let transcriptionFileName = "dictation_response.json"

  private static var transcriptionFileURL: URL? {
    AppGroup.containerURL?.appendingPathComponent(transcriptionFileName)
  }
}

final class DarwinNotificationObserver: @unchecked Sendable {

  init(name: String, callback: @escaping () -> Void) {
    self.name = name
    self.callback = callback

    let center = CFNotificationCenterGetDarwinNotifyCenter()
    let observer = Unmanaged.passRetained(self).toOpaque()

    CFNotificationCenterAddObserver(
      center,
      observer,
      { _, observer, _, _, _ in
        guard let observer else { return }
        let obj = Unmanaged<DarwinNotificationObserver>.fromOpaque(observer).takeUnretainedValue()
        obj.callback()
      },
      name as CFString,
      nil,
      .deliverImmediately,
    )
    self.isObserving = true
  }

  deinit {
    if self.isObserving {
      let center = CFNotificationCenterGetDarwinNotifyCenter()
      let observer = Unmanaged.passUnretained(self).toOpaque()
      CFNotificationCenterRemoveObserver(center, observer, CFNotificationName(self.name as CFString), nil)
    }
  }

  func stopObserving() {
    guard self.isObserving else { return }
    self.isObserving = false

    let center = CFNotificationCenterGetDarwinNotifyCenter()
    let observer = Unmanaged.passUnretained(self).toOpaque()
    CFNotificationCenterRemoveObserver(center, observer, CFNotificationName(self.name as CFString), nil)

    Unmanaged.passUnretained(self).release()
  }

  private let name: String
  private let callback: () -> Void
  private var isObserving = false
}
