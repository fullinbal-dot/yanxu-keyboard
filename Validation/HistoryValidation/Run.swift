import Foundation

@main
struct TextHistoryValidation {
  static func main() throws {
    let fm = FileManager.default
    let directory = HistoryTestEnvironment.directory
    let settings = SharedSettings()
    try fm.createDirectory(at: directory, withIntermediateDirectories: true)
    defer {
      try? fm.removeItem(at: directory)
      settings.defaults.removePersistentDomain(forName: HistoryTestEnvironment.suiteName)
    }
    var passed = 0
    func check(_ condition: @autoclosure () -> Bool, _ name: String) {
      guard condition() else { fatalError("FAIL " + name) }
      passed += 1
      print("PASS " + name)
    }
    let store = HistoryStore(containerURL: directory)
    let now = Date(timeIntervalSince1970: 1_800_000_000)
    let boundary = now.addingTimeInterval(-7 * 24 * 3600)
    let newer = HistoryRecord(id: UUID(), date: now, transcription: "synthetic newest")
    let exact = HistoryRecord(id: UUID(), date: boundary, transcription: "synthetic boundary")
    let expired = HistoryRecord(id: UUID(), date: boundary.addingTimeInterval(-1), transcription: "synthetic expired")
    let retained = store.retainedRecords(for: .pastWeek, in: [newer, exact, expired], now: now)
    check(retained.map(\.id) == [newer.id, exact.id], "one-week boundary includes exact cutoff and excludes older by one second")
    check(store.retainedRecords(for: .never, in: [newer], now: now).isEmpty, "never retains no text")

    let audioDirectory = directory.appendingPathComponent("audio", isDirectory: true)
    for invalid: String? in [nil, "", ".", "..", "../outside.caf", "/", "nested/file.caf", "\\"] {
      check(store.audioFileURL(for: invalid) == nil, "missing or unsafe audio name cannot resolve a directory: " + String(describing: invalid))
    }
    check(!fm.fileExists(atPath: audioDirectory.path), "rejecting empty names does not even create an audio directory")

    let oldJSON = """
    [{"id":"00000000-0000-0000-0000-000000000001","date":"2026-11-26T00:00:00Z","duration":2.5,"transcription":"synthetic legacy","audioFileName":"old.caf","waveformSamples":[0.25,0.5]}]
    """
    try Data(oldJSON.utf8).write(to: directory.appendingPathComponent("history.json"))
    let old = try store.readRecords()
    check(old.count == 1 && old[0].audioFileName == "old.caf" && old[0].waveformSamples == [0.25, 0.5], "legacy JSON with audio and waveform still decodes")

    let minimalJSON = """
    [{"id":"00000000-0000-0000-0000-000000000002","date":"2026-11-26T00:00:00Z","duration":1,"transcription":"synthetic text only"}]
    """
    try Data(minimalJSON.utf8).write(to: directory.appendingPathComponent("history.json"))
    let textOnly = try store.readRecords()
    check(textOnly.count == 1 && textOnly[0].audioFileName == nil && textOnly[0].waveformSamples.isEmpty, "JSON without audio filename or waveform decodes")

    let encoder = JSONEncoder()
    encoder.dateEncodingStrategy = .iso8601
    let encoded = try encoder.encode([newer])
    let encodedObject = try JSONSerialization.jsonObject(with: encoded) as! [[String: Any]]
    check(encodedObject[0]["audioFileName"] == nil, "new text-only JSON omits audio filename")
    try encoded.write(to: directory.appendingPathComponent("history.json"))
    try fm.createDirectory(at: audioDirectory, withIntermediateDirectories: true)
    let sentinel = audioDirectory.appendingPathComponent("unrelated-fixture.caf")
    try Data("synthetic sentinel".utf8).write(to: sentinel)
    store.deleteAllRecords()
    check(fm.fileExists(atPath: audioDirectory.path) && fm.fileExists(atPath: sentinel.path), "deleting text-only history leaves audio directory and unrelated fixture intact")
    let afterDeletion = try store.readRecords()
    check(afterDeletion.isEmpty, "text-only history was deleted")

    settings.defaults.set(false, forKey: TextHistoryPreferences.enabledKey)
    settings.defaults.set(HistoryRetentionPolicy.forever.rawValue, forKey: TextHistoryPreferences.retentionKey)
    TextHistoryPreferences.configureIfNeeded(defaults: settings.defaults)
    check(settings.retainDictationHistory && settings.retentionPolicy == .pastWeek, "one-time migration changes old false/forever to enabled/pastWeek")
    settings.defaults.set(false, forKey: TextHistoryPreferences.enabledKey)
    settings.defaults.set(HistoryRetentionPolicy.last5.rawValue, forKey: TextHistoryPreferences.retentionKey)
    TextHistoryPreferences.configureIfNeeded(defaults: settings.defaults)
    check(!settings.retainDictationHistory && settings.retentionPolicy == .last5, "later user choices survive subsequent migration calls")

    settings.defaults.set(true, forKey: TextHistoryPreferences.enabledKey)
    settings.defaults.set(HistoryRetentionPolicy.pastWeek.rawValue, forKey: TextHistoryPreferences.retentionKey)
    try encoder.encode([newer, exact, expired]).write(to: directory.appendingPathComponent("history.json"))
    store.applyRetentionPolicy(now: now)
    let afterRetention = try store.readRecords()
    check(afterRetention.map(\.id) == [newer.id, exact.id], "applying pastWeek rewrites only text records within the inclusive one-week boundary")
    check(fm.fileExists(atPath: sentinel.path), "retention of text-only records does not remove unrelated old audio")
    store.deleteAllRecords()
    let suppliedAudio = HistoryRecord(id: UUID(), date: now, duration: 2,
      transcription: "synthetic new text", audioFileName: "never-retain.caf", waveformSamples: [1])
    check(store.saveRecord(suppliedAudio), "text save succeeds")
    let saved = try store.readRecords()
    check(saved.count == 1 && saved[0].audioFileName == nil && saved[0].waveformSamples.isEmpty,
      "new records are text-only even when caller supplies legacy audio metadata")
    check(store.saveTextRecord(text: "synthetic replacement", id: suppliedAudio.id), "AU text helper succeeds")
    let afterReplacement = try store.readRecords()
    check(afterReplacement.count == 1, "repeated request identifier does not duplicate text history")
    settings.defaults.set(false, forKey: TextHistoryPreferences.enabledKey)
    check(!store.saveTextRecord(text: "synthetic disabled"), "disabled text history does not save a record")
    check(fm.fileExists(atPath: sentinel.path), "save and migration never purge unrelated old audio")
    print("\(passed)/\(passed) isolated text-history assertions passed")
  }
}
