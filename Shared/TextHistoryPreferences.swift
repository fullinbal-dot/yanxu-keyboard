import Foundation

/// Applies the user's explicitly requested text-only, one-week default once.
/// A later user choice is never overwritten by subsequent app launches.
enum TextHistoryPreferences {
  static let enabledKey = "retainDictationHistory"
  static let retentionKey = "retentionPolicy"
  static let migrationKey = "textOnlyWeekHistoryDefaultsV1"

  static func configureIfNeeded(defaults: UserDefaults) {
    guard !defaults.bool(forKey: self.migrationKey) else { return }
    defaults.set(true, forKey: self.enabledKey)
    defaults.set(HistoryRetentionPolicy.pastWeek.rawValue, forKey: self.retentionKey)
    defaults.set(true, forKey: self.migrationKey)
    defaults.synchronize()
  }
}

enum HistoryRetentionPolicy: String, CaseIterable, Sendable {
  case never
  case last5
  case last25
  case last50
  case last100
  case last500
  case past24Hours
  case pastWeek
  case pastMonth
  case forever

  var displayNameKey: String {
    switch self {
    case .never: "Never"
    case .last5: "最近 5 条文字"
    case .last25: "最近 25 条文字"
    case .last50: "最近 50 条文字"
    case .last100: "最近 100 条文字"
    case .last500: "最近 500 条文字"
    case .past24Hours: "Past 24 hours"
    case .pastWeek: "Past week"
    case .pastMonth: "Past month"
    case .forever: "Forever"
    }
  }

  var shortDisplayNameKey: String {
    switch self {
    case .never: "Never"
    case .last5: "Last 5"
    case .last25: "Last 25"
    case .last50: "Last 50"
    case .last100: "Last 100"
    case .last500: "Last 500"
    case .past24Hours: "24 hours"
    case .pastWeek: "1 week"
    case .pastMonth: "1 month"
    case .forever: "Forever"
    }
  }
}
