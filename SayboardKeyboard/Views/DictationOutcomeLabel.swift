
import SwiftUI

struct DictationOutcomeLabel: View {

  let outcome: DictationOutcome
  let onDismiss: () -> Void

  var body: some View {
    self.labelText
      .multilineTextAlignment(.center)
      .fixedSize(horizontal: false, vertical: true)
      .font(.subheadline.weight(.semibold))
      .foregroundStyle(.secondary)
      .padding(.horizontal, 12.kbScaled)
      .padding(.top, 4.kbScaled)
      .padding(.bottom, 8.kbScaled)
      .task(id: self.outcome) {
        try? await Task.sleep(for: Self.visibleDuration)
        guard !Task.isCancelled else { return }
        self.onDismiss()
      }
  }

  private static let visibleDuration = Duration.seconds(4)

  private var labelText: Text {
    let text = Text(self.message)
    guard self.outcome == .engineFailed else { return text }
    return Text(verbatim: "\u{26A0}\u{FE0F} ") + text
  }

  private var message: LocalizedStringKey {
    switch self.outcome {
    case .noSpeech: "No speech recognized. Try speaking again"
    case .engineFailed: "Dictation failed. Try a different speech model in Altboard"
    case .sessionPrepared: "录音会话已准备。请回到输入框，重新按住说话；松开后自动整理并输入。"
    case .originalInserted: "已输入原始转写。"
    }
  }
}
