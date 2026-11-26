import Foundation

// Test-only locations. Never points at installed apps or user history.
enum HistoryTestEnvironment {
  static let token = UUID().uuidString
  static let suiteName = "org.yanxu.history-validation." + token
  static let directory = FileManager.default.temporaryDirectory
    .appendingPathComponent("logos-text-history-" + token, isDirectory: true)
}

enum AppGroup {
  static var containerURL: URL? { HistoryTestEnvironment.directory }
}

// Only settings access is substituted; the production store, retention policy,
// JSON model and one-time migration execute unchanged.
struct SharedSettings {
  let defaults = UserDefaults(suiteName: HistoryTestEnvironment.suiteName)!
  var retainDictationHistory: Bool {
    (self.defaults.object(forKey: TextHistoryPreferences.enabledKey) as? Bool) ?? true
  }
  var retentionPolicy: HistoryRetentionPolicy {
    self.defaults.string(forKey: TextHistoryPreferences.retentionKey)
      .flatMap(HistoryRetentionPolicy.init(rawValue:)) ?? .pastWeek
  }
}
