
import SwiftUI

enum LLMError {
  case noTextBeforeCursor
  case cleanupUnavailable
  case processingFailed
  case timedOut
  case documentChanged

  var icon: String {
    switch self {
    case .noTextBeforeCursor, .documentChanged: "character.cursor.ibeam"
    case .cleanupUnavailable: "square.and.arrow.down"
    case .processingFailed, .timedOut: "exclamationmark.bubble"
    }
  }

  var message: LocalizedStringKey {
    switch self {
    case .noTextBeforeCursor:
      "To use AI actions, make sure the text field has text and the cursor is after it"
    case .cleanupUnavailable:
      "本地文字模型未就绪，请通过电脑导入。"
    case .processingFailed:
      "本机文字整理未完成，请重试。"
    case .timedOut:
      "本机文字整理超时或后台时间不足，请重试。"
    case .documentChanged:
      "输入框内容已改变，已停止替换。请重新选择要整理的文字。"
    }
  }

  var canRetry: Bool {
    switch self {
    case .cleanupUnavailable, .processingFailed, .timedOut: true
    case .noTextBeforeCursor, .documentChanged: false
    }
  }

  var buttonTitle: LocalizedStringKey { "知道了" }
}

struct LLMErrorPrompt: View {

  let error: LLMError

  @ObservedObject var keyboardState: KeyboardState

  var body: some View {
    VStack(spacing: 12.kbScaled) {
      Image(systemName: self.error.icon)
        .font(.system(size: 40.kbScaled))
        .foregroundStyle(.blue)

      Text(self.error.message)
        .font(.subheadline.weight(.semibold))
        .multilineTextAlignment(.center)
        .padding(.horizontal, 32.kbScaled)

      if self.error.canRetry, KeyboardViewController.activeInstance?.pendingAutoActionText != nil {
        Button("重试本次整理") {
          KeyboardViewController.activeInstance?.retryPendingDictationCleanup()
        }
        .buttonStyle(.borderedProminent)
      }

      Button {
        withAnimation(.easeOut(duration: 0.12)) { self.keyboardState.llmError = nil }
      } label: {
        Text(self.error.buttonTitle)
          .font(.subheadline.weight(.semibold))
          .foregroundStyle(.white)
          .padding(.horizontal, 20.kbScaled)
          .frame(minHeight: 40.kbScaled)
          .background(.blue, in: Capsule())
      }
      .padding(.horizontal, 32.kbScaled)
    }
    .frame(maxWidth: .infinity, maxHeight: .infinity)
  }
}
