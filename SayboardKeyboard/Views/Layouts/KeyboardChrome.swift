import SwiftUI
import UIKit

struct KeyboardChromeMetrics {

  @MainActor
  init(keyboardState: KeyboardState) {
    let compact = keyboardState.selectedVariantSupportsTranslation
    let side: CGFloat = (compact ? 43 : 45).kbScaled
    let wide: CGFloat = 92.kbScaled
    self.sideButtonWidth = side
    self.trashWidth = side
    self.returnWidth = wide
  }

  @MainActor
  static var buttonSpacing: CGFloat {
    6.kbScaled
  }

  @MainActor
  static var keyHeight: CGFloat {
    45.kbScaled
  }

  @MainActor
  static var keyCornerRadius: CGFloat {
    8.5.kbScaled
  }

  let sideButtonWidth: CGFloat
  let trashWidth: CGFloat
  let returnWidth: CGFloat

}

struct KeyboardBottomRow: View {

  let proxy: KeyboardProxy
  let metrics: KeyboardChromeMetrics

  @ObservedObject var keyboardState: KeyboardState

  var body: some View {
    HStack(spacing: KeyboardChromeMetrics.buttonSpacing) {
      if UIDevice.current.userInterfaceIdiom == .pad {
        GlobeKey(fixedWidth: self.metrics.sideButtonWidth)
      }

      SpaceBarKey(
        useCustomSpaceBar: self.keyboardState.useCustomSpaceBar,
        onSpace: { self.proxy.insertSpace() },
        onCursorMove: { self.proxy.adjustTextPosition($0) },
      )

      KeyButton(content: .systemImage("return.left"), fixedWidth: self.metrics.returnWidth) {
        self.proxy.insertText("\n")
      }
    }
    .padding(.horizontal, 4.kbScaled)
    .padding(.bottom, 4.kbScaled)
  }
}

struct ClearTextKey: View {

  let proxy: KeyboardProxy
  let fixedWidth: CGFloat

  var body: some View {
    KeyButton(
      content: .systemImage("trash"),
      fixedWidth: self.fixedWidth,
      fillOnPress: true,
      firesHaptic: false,
    ) {
      self.proxy.deleteAll()
    }
  }
}

@MainActor
enum KeyboardActions {

  static func tapLLM(state: KeyboardState, proxy: KeyboardProxy) {
    guard !state.isDictationLocked else {
      self.openUnlock(proxy: proxy)
      return
    }
    withAnimation { state.showLLMActions.toggle() }
  }

  static func longPressLLM(state: KeyboardState, proxy: KeyboardProxy) {
    guard !state.isDictationLocked else {
      self.openUnlock(proxy: proxy)
      return
    }
    let resolved = state.longPressLLMAction.resolve(
      defaultAction: .rewrite,
      customPrompts: state.llmCustomPrompts,
      disabledActions: state.disabledLLMActions,
    )
    if let resolved {
      proxy.requestLLMProcessing(resolved.action, resolved.customPromptId)
    } else {
      state.showLLMActions = true
    }
  }

  private static func openUnlock(proxy: KeyboardProxy) {
    guard let url = DeepLink.unlockURL else { return }
    proxy.openURL(url)
  }
}
