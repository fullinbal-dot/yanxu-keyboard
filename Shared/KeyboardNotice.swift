import Foundation

/// Status codes only: no audio, transcription, editor contents, or model output.
enum KeyboardNotice: String {
  case fullAccessMissing, microphoneDenied, speechModelMissing, textModelMissing
  case noText, cleanupFailed, cleanupTimedOut, documentChanged, modelPreparing
  case noSpeech, recognitionFailed, sessionPrepared, originalInserted

  var message: String {
    switch self {
    case .fullAccessMissing: "键盘未开启完全访问。"
    case .microphoneDenied: "麦克风权限未开启。"
    case .speechModelMissing: "本地语音模型未就绪。"
    case .textModelMissing: "本地文字模型未就绪。"
    case .noText: "没有可整理的文字。"
    case .cleanupFailed: "本机文字整理未完成。"
    case .cleanupTimedOut: "本机文字整理超时或后台时间不足。"
    case .documentChanged: "输入框已改变，本次替换已取消。"
    case .modelPreparing: "正在准备本地语音模型。"
    case .noSpeech: "未识别到语音。"
    case .recognitionFailed: "本机语音识别失败。"
    case .sessionPrepared: "录音会话已准备。"
    case .originalInserted: "已输入原始转写。"
    }
  }

  struct Record: Identifiable {
    let id: Int
    let time: String
    let notice: KeyboardNotice
  }

  static func readRecords() -> [Record] {
    guard let url = DiagnosticLog.fileURL,
          let contents = try? String(contentsOf: url, encoding: .utf8) else { return [] }
    return contents.split(separator: "\n").enumerated().compactMap { index, line in
      guard let range = line.range(of: "keyboard-notice: "),
            let notice = KeyboardNotice(rawValue: String(line[range.upperBound...])) else { return nil }
      return Record(id: index, time: String(line.prefix(23)), notice: notice)
    }.reversed()
  }
}
