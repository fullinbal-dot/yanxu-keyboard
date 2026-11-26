import SwiftUI
import UIKit

extension UIColor {
  static var keyBackground: UIColor { .logosKeyBackground }

  static var keyPressedBackground: UIColor { .logosKeyPressedBackground }
}

extension View {
  func keyPressTransition(isPressed: Bool) -> some View {
    self.transaction(value: isPressed) { transaction in
      transaction.animation = isPressed ? nil : .easeOut(duration: 0.02)
    }
  }
}

enum KeyShape {
  case pill
  case rounded
}

extension View {
  @MainActor
  func keyBackground(shape: KeyShape, fill: Color, isPressed: Bool) -> some View {
    self.background {
      Group {
        switch shape {
        case .pill:
          Capsule(style: .continuous).fill(fill)
        case .rounded:
          RoundedRectangle(cornerRadius: KeyboardChromeMetrics.keyCornerRadius, style: .continuous).fill(fill)
        }
      }
      .keyPressTransition(isPressed: isPressed)
    }
  }
}

struct KeyboardProxy {
  let insertText: (String) -> Void
  let insertSpace: () -> Void
  let deleteBackward: () -> Void
  let deleteAll: () -> Void
  let advanceToNextInputMode: () -> Void
  let openURL: (URL) -> Void
  let startDictation: () -> Void
  let stopDictation: () -> Void
  let cancelDictation: () -> Void
  let toggleDictation: () -> Void
  let resolveHost: () -> Void
  let requestLLMProcessing: (LLMAction, UUID?) -> Void
  let adjustTextPosition: (Int) -> Void
  let undoLLM: () -> Void
  let redoLLM: () -> Void
  let setActionBarVisible: (Bool) -> Void
  let setStatusStripHeight: (CGFloat) -> Void
}

enum SetupBlocker {
  case fullAccessMissing
  case micDenied
  case noModel
  case modelRemovedByUpdate

  var icon: String {
    switch self {
    case .fullAccessMissing: "lock.open"
    case .micDenied: "mic.slash"
    case .noModel, .modelRemovedByUpdate: "arrow.down.circle"
    }
  }

  var message: LocalizedStringKey {
    switch self {
    case .fullAccessMissing: "Full Access is disabled. Open the Altboard app for setup instructions"
    case .micDenied: "Microphone is disabled. Allow Altboard microphone access to recognize your speech"
    case .noModel: "本地语音模型未就绪，请通过电脑重新导入。"
    case .modelRemovedByUpdate: "本地语音模型未就绪，请通过电脑重新导入。"
    }
  }

  var buttonTitle: LocalizedStringKey {
    switch self {
    case .fullAccessMissing: "Open Settings"
    case .micDenied: "Open Settings"
    case .noModel, .modelRemovedByUpdate: "查看本地模型"
    }
  }

  var linkURL: URL? {
    switch self {
    case .fullAccessMissing: nil
    case .micDenied: DeepLink.setupMicURL
    case .noModel, .modelRemovedByUpdate: DeepLink.modelsURL
    }
  }
}

struct RectKeyStyle: ButtonStyle {
  var fixedWidth: CGFloat?
  var shape = KeyShape.rounded
  var pressEffect = true
  var fillOnPress = false
  var pressedBinding: Binding<Bool>?

  func makeBody(configuration: Configuration) -> some View {
    let showPressed = configuration.isPressed && self.pressEffect
    let fill = Color(showPressed ? .keyPressedBackground : .keyBackground)
    return configuration.label
      .symbolVariant(self.fillOnPress && configuration.isPressed ? .fill : .none)
      .contentTransition(.identity)
      .transaction(value: configuration.isPressed) { $0.animation = nil }
      .foregroundStyle(.primary)
      .frame(maxWidth: self.fixedWidth ?? .infinity)
      .frame(width: self.fixedWidth, height: KeyboardChromeMetrics.keyHeight)
      .keyBackground(shape: self.shape, fill: fill, isPressed: showPressed)
      .onChange(of: configuration.isPressed) { _, new in
        self.pressedBinding?.wrappedValue = new
      }
  }
}

struct KeyboardView: View {

  let proxy: KeyboardProxy

  @ObservedObject var keyboardState: KeyboardState

  var body: some View {
    Group {
      switch self.keyboardState.keyboardKind {
      case .standard:
        StandardKeyboardLayout(proxy: self.proxy, keyboardState: self.keyboardState)
      case .extended:
        ExtendedKeyboardLayout(proxy: self.proxy, keyboardState: self.keyboardState)
      }
    }
    .padding(.top, 14.5.kbScaled)
    .background { GreekKeyboardBackground() }
    .onAppear {
      self.proxy.setStatusStripHeight(0)
      self.keyboardState.openURLAction = { [openURL] url in openURL(url) }
      self.recordNotice(self.currentNotice)
    }
    .onChange(of: self.currentNotice) { _, notice in self.recordNotice(notice) }
    .environment(\.keyboardHapticsEnabled, self.keyboardState.keyboardHapticsEnabled)
  }

  @Environment(\.openURL) private var openURL

  private var currentNotice: KeyboardNotice? {
    if !self.keyboardState.hasFullAccess { return .fullAccessMissing }
    if !self.keyboardState.isMicrophoneAuthorized { return .microphoneDenied }
    if !self.keyboardState.hasUsableModel { return .speechModelMissing }
    if let error = self.keyboardState.llmError {
      return switch error {
      case .noTextBeforeCursor: .noText
      case .cleanupUnavailable: .textModelMissing
      case .processingFailed: .cleanupFailed
      case .timedOut: .cleanupTimedOut
      case .documentChanged: .documentChanged
      }
    }
    if self.keyboardState.isModelLoading && self.keyboardState.isProcessing { return .modelPreparing }
    guard let outcome = self.keyboardState.dictationOutcome else { return nil }
    return switch outcome {
    case .noSpeech: .noSpeech
    case .engineFailed: .recognitionFailed
    case .sessionPrepared: .sessionPrepared
    case .originalInserted: .originalInserted
    }
  }

  private func recordNotice(_ notice: KeyboardNotice?) {
    guard let notice else { return }
    DiagnosticLog.write("keyboard-notice: " + notice.rawValue)
  }
}
