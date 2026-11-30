import SwiftUI

struct StandardKeyboardLayout: View {

  let proxy: KeyboardProxy

  @ObservedObject var keyboardState: KeyboardState

  var body: some View {
    VStack(spacing: 0) {
      VStack(spacing: 8.5.kbScaled) {
        self.micRow
        KeyboardBottomRow(proxy: self.proxy, metrics: self.chrome, keyboardState: self.keyboardState)
      }
    }
  }

  private var chrome: KeyboardChromeMetrics {
    KeyboardChromeMetrics(keyboardState: self.keyboardState)
  }

  private var micRow: some View {
    ZStack(alignment: .bottom) {
      self.sideButtons
      MicButtonWithPulse(sizing: .standard, proxy: self.proxy, keyboardState: self.keyboardState)
        .padding(.bottom, 6.kbScaled)
    }
    .padding(.horizontal, 4.kbScaled)
  }

}

extension StandardKeyboardLayout {
  private var sideButtons: some View {
    HStack(alignment: .bottom, spacing: KeyboardChromeMetrics.buttonSpacing) {
      ClearTextKey(proxy: self.proxy, fixedWidth: self.chrome.trashWidth)

      if self.keyboardState.selectedVariantSupportsTranslation {
        TranslateToggleButton(fixedWidth: self.chrome.sideButtonWidth, keyboardState: self.keyboardState)
          .transition(.opacity.combined(with: .scale))
      }
      Spacer()
      VStack(alignment: .trailing, spacing: 8.5.kbScaled) {
        if self.keyboardState.hasLLMHistory {
          self.undoRedoRow
            .transition(.opacity.combined(with: .move(edge: .bottom)))
        }
        HStack(spacing: KeyboardChromeMetrics.buttonSpacing) {
          KeyButton(
            content: .systemImage("delete.left"),
            fixedWidth: self.chrome.sideButtonWidth,
            fillOnPress: true,
          ) {
            self.proxy.deleteBackward()
          }
          .buttonRepeatBehavior(.enabled)
        }
      }
    }
    .animation(.easeInOut(duration: 0.35), value: self.keyboardState.selectedVariantSupportsTranslation)
    .animation(.easeInOut(duration: 0.25), value: self.keyboardState.hasLLMHistory)
  }

  private var undoRedoRow: some View {
    HStack(spacing: KeyboardChromeMetrics.buttonSpacing) {
      KeyButton(
        content: .systemImage("arrow.uturn.backward"),
        fixedWidth: self.chrome.sideButtonWidth,
        firesHaptic: false,
      ) {
        self.proxy.undoLLM()
      }
      .disabled(!self.keyboardState.canUndoLLM)
      .opacity(self.keyboardState.canUndoLLM ? 1 : 0.35)

      KeyButton(
        content: .systemImage("arrow.uturn.forward"),
        fixedWidth: self.chrome.sideButtonWidth,
        firesHaptic: false,
      ) {
        self.proxy.redoLLM()
      }
      .disabled(!self.keyboardState.canRedoLLM)
      .opacity(self.keyboardState.canRedoLLM ? 1 : 0.35)
    }
  }


}
