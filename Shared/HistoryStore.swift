import Foundation

struct HistoryStore: Sendable {

  static let shared = Self()

  private let containerOverride: URL?

  init(containerURL: URL? = nil) { self.containerOverride = containerURL }

  private var containerURL: URL? { self.containerOverride ?? AppGroup.containerURL }

  static func configureTextHistoryDefaultsIfNeeded() {
    TextHistoryPreferences.configureIfNeeded(defaults: SharedSettings().defaults)
  }

  @discardableResult
  func saveTextRecord(text: String, id: UUID = UUID(), duration: TimeInterval = 0,
    date: Date = Date()) -> Bool {
    guard SharedSettings().retainDictationHistory else { return false }
    return self.saveRecord(HistoryRecord(id: id, date: date, duration: duration, transcription: text))
  }

  var audioDirectoryURL: URL? {
    guard let container = self.containerURL else { return nil }
    let audioDir = container.appendingPathComponent(self.audioDirectoryName)
    if !FileManager.default.fileExists(atPath: audioDir.path) {
      try? FileManager.default.createDirectory(
        at: audioDir,
        withIntermediateDirectories: true,
        attributes: [.protectionKey: FileProtectionType.completeUnlessOpen],
      )
    }
    return audioDir
  }

  func audioFileURL(for fileName: String?) -> URL? {
    // Missing/empty names in text-only or legacy records never resolve to the audio directory.
    guard let fileName, !fileName.isEmpty, fileName != ".", fileName != "..",
          !fileName.contains("/"), !fileName.contains("\\") else { return nil }
    return self.audioDirectoryURL?.appendingPathComponent(fileName)
  }

  func audioStorageSize() -> Int64 {
    guard let url = audioDirectoryURL else { return 0 }
    guard FileManager.default.fileExists(atPath: url.path) else { return 0 }
    guard
      let enumerator = FileManager.default.enumerator(
        at: url,
        includingPropertiesForKeys: [.fileSizeKey],
      )
    else {
      return 0
    }
    var total: Int64 = 0
    for case let fileURL as URL in enumerator {
      if let size = try? fileURL.resourceValues(forKeys: [.fileSizeKey]).fileSize {
        total += Int64(size)
      }
    }
    return total
  }

  func historyModificationDate() -> Date? {
    guard let url = historyFileURL else { return nil }
    return try? url.resourceValues(forKeys: [.contentModificationDateKey]).contentModificationDate
  }

  func loadRecords() -> [HistoryRecord] {
    (try? self.readRecords()) ?? []
  }

  func readRecords() throws -> [HistoryRecord] {
    guard let url = historyFileURL, FileManager.default.fileExists(atPath: url.path) else { return [] }
    let data = try Data(contentsOf: url)
    let records = try JSONDecoder.historyDecoder.decode([HistoryRecord].self, from: data)
    return records.sorted { $0.date > $1.date }
  }

  @discardableResult
  func saveRecord(_ record: HistoryRecord) -> Bool {
    guard SharedSettings().retainDictationHistory, SharedSettings().retentionPolicy != .never,
          var records = try? self.readRecords() else { return false }
    // Existing JSON may reference legacy audio; every newly saved record is text-only.
    let textRecord = HistoryRecord(id: record.id, date: record.date, duration: record.duration,
      transcription: record.transcription)
    records.removeAll { $0.id == textRecord.id }
    records.insert(textRecord, at: 0)
    return self.writeRecords(records)
  }

  func deleteRecord(id: UUID) {
    guard var records = try? self.readRecords() else { return }
    guard let index = records.firstIndex(where: { $0.id == id }) else { return }
    let record = records[index]
    self.deleteAudioFile(named: record.audioFileName)
    records.remove(at: index)
    self.writeRecords(records)
  }

  func deleteAllRecords() {
    let records = self.loadRecords()
    for record in records {
      self.deleteAudioFile(named: record.audioFileName)
    }
    self.writeRecords([])
  }

  func retainedRecords(
    for policy: HistoryRetentionPolicy,
    in records: [HistoryRecord],
    now: Date = Date(),
  ) -> [HistoryRecord] {
    switch policy {
    case .never: []
    case .last5: Array(records.prefix(self.countLimit5))
    case .last25: Array(records.prefix(self.countLimit25))
    case .last50: Array(records.prefix(self.countLimit50))
    case .last100: Array(records.prefix(self.countLimit100))
    case .last500: Array(records.prefix(self.countLimit500))
    case .past24Hours: self.records(in: records, newerThan: self.hoursInDay, from: now)
    case .pastWeek: self.records(in: records, newerThan: self.hoursInWeek, from: now)
    case .pastMonth: self.records(in: records, newerThan: self.hoursInMonth, from: now)
    case .forever: records
    }
  }

  func recordsToDeleteCount(for policy: HistoryRetentionPolicy) -> Int {
    let records = self.loadRecords()
    return records.count - self.retainedRecords(for: policy, in: records).count
  }

  func applyRetentionPolicy(now: Date = Date()) {
    guard let records = try? self.readRecords() else { return }
    let retained = self.retainedRecords(for: SharedSettings().retentionPolicy, in: records, now: now)
    let retainedIDs = Set(retained.map(\.id))
    for record in records where !retainedIDs.contains(record.id) {
      self.deleteAudioFile(named: record.audioFileName)
    }
    self.writeRecords(retained)
  }

  private let historyFileName = "history.json"
  private let audioDirectoryName = "audio"

  private let countLimit5 = 5
  private let countLimit25 = 25
  private let countLimit50 = 50
  private let countLimit100 = 100
  private let countLimit500 = 500

  private let hoursInDay = 24
  private let hoursInWeek = 168
  private let hoursInMonth = 720

  private var historyFileURL: URL? {
    self.containerURL?.appendingPathComponent(self.historyFileName)
  }

  @discardableResult
  private func writeRecords(_ records: [HistoryRecord]) -> Bool {
    guard let url = historyFileURL,
          let data = try? JSONEncoder.historyEncoder.encode(records) else { return false }
    do {
      try data.write(to: url, options: [.atomic, .completeFileProtection])
      return true
    } catch { return false }
  }

  private func deleteAudioFile(named fileName: String?) {
    guard let url = audioFileURL(for: fileName) else { return }
    try? FileManager.default.removeItem(at: url)
  }

  private func records(in records: [HistoryRecord], newerThan hours: Int, from now: Date) -> [HistoryRecord] {
    let cutoff = now.addingTimeInterval(-Double(hours) * 3600)
    return records.filter { $0.date >= cutoff }
  }
}

extension JSONDecoder {
  fileprivate static let historyDecoder: JSONDecoder = {
    let decoder = JSONDecoder()
    decoder.dateDecodingStrategy = .iso8601
    return decoder
  }()
}

extension JSONEncoder {
  fileprivate static let historyEncoder: JSONEncoder = {
    let encoder = JSONEncoder()
    encoder.dateEncodingStrategy = .iso8601
    encoder.outputFormatting = .prettyPrinted
    return encoder
  }()
}
