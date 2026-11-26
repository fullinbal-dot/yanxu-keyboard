import SwiftUI

struct MicSizing {
  let buttonWidth: CGFloat
  let buttonHeight: CGFloat
  let cornerRadius: CGFloat
  let labelWidth: CGFloat
  let labelHeight: CGFloat
  let spinnerSize: CGFloat
  let waveformScale: CGFloat
  let pulseRingSpacing: CGFloat
}

extension MicSizing {
  @MainActor
  static var standard: MicSizing {
    MicSizing(buttonWidth: 106.kbScaled, buttonHeight: 106.kbScaled, cornerRadius: 53.kbScaled,
      labelWidth: 56.kbScaled, labelHeight: 42.kbScaled, spinnerSize: 42.kbScaled,
      waveformScale: 1, pulseRingSpacing: 24.kbScaled)
  }

  @MainActor
  static func extended(width: CGFloat) -> MicSizing {
    let scale: CGFloat = (74.0 / 106.0) * 0.82
    return MicSizing(buttonWidth: width, buttonHeight: KeyboardChromeMetrics.keyHeight,
      cornerRadius: KeyboardChromeMetrics.keyHeight / 2, labelWidth: 56.kbScaled * scale,
      labelHeight: 42.kbScaled * scale, spinnerSize: 42.kbScaled * scale,
      waveformScale: scale, pulseRingSpacing: 24.kbScaled * (74.0 / 106.0))
  }
}

private enum MicPhase: Equatable {
  case idle, recording, recognizing, polishing, success

  var title: String {
    switch self {
    case .idle: "按住说话"
    case .recording: "松开结束"
    case .recognizing: "识别中"
    case .polishing: "整理中"
    case .success: "已输入"
    }
  }

  var symbol: String {
    switch self {
    case .idle, .recording: "mic.fill"
    case .recognizing: "text.magnifyingglass"
    case .polishing: "text.alignleft"
    case .success: "checkmark"
    }
  }

  var accent: Color {
    switch self {
    case .idle, .recognizing: MicPalette.bronze
    case .recording: MicPalette.gold
    case .polishing: MicPalette.teal
    case .success: MicPalette.olive
    }
  }
}

private enum MicPalette {
  static let parchment = Color(red: 0.95, green: 0.90, blue: 0.79)
  static let bronze = Color(red: 0.60, green: 0.43, blue: 0.22)
  static let gold = Color(red: 0.88, green: 0.73, blue: 0.43)
  static let teal = Color(red: 0.09, green: 0.25, blue: 0.24)
  static let lightTeal = Color(red: 0.51, green: 0.69, blue: 0.65)
  static let olive = Color(red: 0.35, green: 0.43, blue: 0.22)
  static let paleOlive = Color(red: 0.88, green: 0.91, blue: 0.80)
  static let night = Color(red: 0.12, green: 0.19, blue: 0.18)
}

struct MicAnimatedButton: View {
  let sizing: MicSizing
  let proxy: KeyboardProxy
  @ObservedObject var keyboardState: KeyboardState
  var haloExtent: CGFloat = 0

  @Environment(\.accessibilityReduceMotion) private var reduceMotion
  @Environment(\.colorScheme) private var colorScheme
  @State private var isHolding = false
  @State private var pressCancelled = false
  @State private var showsSuccess = false
  @State private var successStartedAt: TimeInterval = 0
  @State private var successTask: Task<Void, Never>?
  @State private var recordingStartCount = 0
  @State private var recordingStopCount = 0

  private var isBusy: Bool {
    self.keyboardState.isProcessing || self.keyboardState.isLLMProcessing
  }

  private var phase: MicPhase {
    if self.keyboardState.isLLMProcessing { return .polishing }
    if self.keyboardState.isProcessing { return .recognizing }
    if self.keyboardState.isRecording || (self.isHolding && !self.pressCancelled) { return .recording }
    if self.showsSuccess { return .success }
    return .idle
  }

  private var ink: Color {
    if self.phase == .recording { return MicPalette.parchment }
    if self.colorScheme == .dark { return MicPalette.parchment }
    return self.phase == .success ? MicPalette.olive : MicPalette.teal
  }

  var body: some View {
    TimelineView(.animation(minimumInterval: 1.0 / 30,
      paused: self.phase == .idle || self.reduceMotion)) { timeline in
      let time = self.reduceMotion ? 0 : timeline.date.timeIntervalSinceReferenceDate
      Button(action: {}) {
        self.label(time: time)
      }
      .buttonStyle(MicButtonStyle(width: self.sizing.buttonWidth, height: self.sizing.buttonHeight,
        cornerRadius: self.sizing.cornerRadius, isRecording: self.phase == .recording,
        isRecognizing: self.phase == .recognizing,
        isSuccess: self.phase == .success, isPolishing: self.phase == .polishing))
      .background {
        MicHalo(sizing: self.sizing, extent: self.haloExtent, phase: self.phase, time: time,
          successProgress: self.successProgress(at: timeline.date.timeIntervalSinceReferenceDate),
          reduceMotion: self.reduceMotion)
          .allowsHitTesting(false)
          .accessibilityHidden(true)
      }
      .contentShape(RoundedRectangle(cornerRadius: self.sizing.cornerRadius))
      .allowsHitTesting(!self.isBusy)
      .highPriorityGesture(
        DragGesture(minimumDistance: 0)
          .onChanged { value in
            guard !self.isBusy else { return }
            if !self.isHolding {
              self.isHolding = true
              self.pressCancelled = false
              self.clearSuccess()
              self.keyboardState.dismissMicHint()
              self.proxy.startDictation()
            }
            let bounds = CGRect(x: -24, y: -24,
              width: self.sizing.buttonWidth + 48, height: self.sizing.buttonHeight + 48)
            if !bounds.contains(value.location), !self.pressCancelled {
              self.pressCancelled = true
              self.proxy.cancelDictation()
            }
          }
          .onEnded { _ in
            if self.isHolding, !self.pressCancelled { self.proxy.stopDictation() }
            self.isHolding = false
          }
      )
      .accessibilityElement(children: .ignore)
      .accessibilityLabel("按住说话")
      .accessibilityValue(self.phase.title)
      .accessibilityHint("松开后整理并输入；移出按钮取消。旁白模式下激活一次开始，再次激活结束。")
      .accessibilityAction {
        guard !self.isBusy else { return }
        self.clearSuccess()
        self.proxy.toggleDictation()
      }
    }
    .onChange(of: self.keyboardState.isRecording) { oldValue, recording in
      if recording, !oldValue {
        self.clearSuccess()
        self.recordingStartCount &+= 1
      } else if !recording, oldValue {
        self.recordingStopCount &+= 1
      }
    }
    .onChange(of: self.keyboardState.isProcessing) { _, processing in
      if !processing { self.isHolding = false }
    }
    .onChange(of: self.keyboardState.dictationCompletionGeneration) { _, _ in
      // Only the controller's actual insertion event can display success.
      self.successTask?.cancel()
      self.successStartedAt = Date().timeIntervalSinceReferenceDate
      self.showsSuccess = true
      self.successTask = Task { @MainActor in
        guard (try? await Task.sleep(for: .milliseconds(1200))) != nil else { return }
        self.showsSuccess = false
      }
    }
    .onDisappear {
      if self.isHolding { self.proxy.cancelDictation() }
      self.isHolding = false
      self.clearSuccess()
    }
    .gatedSensoryFeedback(.impact(weight: .medium), trigger: self.recordingStartCount)
    .gatedSensoryFeedback(.impact(weight: .light), trigger: self.recordingStopCount)
  }

  @ViewBuilder
  private func label(time: TimeInterval) -> some View {
    if self.sizing.buttonHeight < 70.kbScaled {
      HStack(spacing: 6.kbScaled) {
        self.glyph(time: time, compact: true)
        if self.sizing.buttonWidth >= 82.kbScaled {
          Text(self.phase.title)
            .font(.system(size: 10.kbScaled, weight: .semibold, design: .serif))
        }
      }
      .foregroundStyle(self.ink)
    } else {
      VStack(spacing: 8.kbScaled) {
        self.glyph(time: time, compact: false)
          .frame(height: 34.kbScaled)
        Text(self.phase.title)
          .font(.system(size: 11.kbScaled, weight: .semibold, design: .serif))
          .tracking(0.8)
      }
      .foregroundStyle(self.ink)
    }
  }

  @ViewBuilder
  private func glyph(time: TimeInterval, compact: Bool) -> some View {
    if self.phase == .recording {
      let level = min(1, max(0, Double(self.keyboardState.audioLevel)))
      HStack(spacing: (compact ? 2.5 : 4).kbScaled) {
        ForEach(0..<5, id: \.self) { index in
          let wave = self.reduceMotion ? 0.5 : 0.5 + 0.5 * sin(time * 9 - Double(index) * 1.1)
          let envelope = [0.55, 0.85, 1.0, 0.85, 0.55][index]
          let height = 7 + (10 + sqrt(level) * 17) * wave * envelope
          Capsule()
            .fill(MicPalette.parchment)
            .frame(width: (compact ? 2.5 : 4).kbScaled,
              height: CGFloat(height).kbScaled * (compact ? 0.55 : 1))
        }
      }
    } else {
      Image(systemName: self.phase.symbol)
        .font(.system(size: (compact ? 18 : 30).kbScaled,
          weight: self.phase == .success ? .semibold : .regular))
        .scaleEffect(self.phase == .polishing && !self.reduceMotion ? 1 + 0.04 * sin(time * 3) : 1)
    }
  }

  private func successProgress(at time: TimeInterval) -> Double {
    min(1, max(0, (time - self.successStartedAt) / 1.2))
  }

  private func clearSuccess() {
    self.successTask?.cancel()
    self.successTask = nil
    self.showsSuccess = false
  }
}

private struct MicHalo: View {
  let sizing: MicSizing
  let extent: CGFloat
  let phase: MicPhase
  let time: TimeInterval
  let successProgress: Double
  let reduceMotion: Bool
  @Environment(\.colorScheme) private var colorScheme

  private var accent: Color {
    guard self.colorScheme == .dark else { return self.phase.accent }
    return switch self.phase {
    case .idle, .recording, .recognizing: MicPalette.gold
    case .polishing: MicPalette.lightTeal
    case .success: MicPalette.paleOlive
    }
  }

  var body: some View {
    ZStack {
      if self.extent > 0, self.phase != .idle {
        if self.reduceMotion {
          self.outline(expansion: self.extent * 0.65)
            .stroke(self.accent.opacity(0.45), lineWidth: 2)
        } else {
          switch self.phase {
          case .recording:
            self.recordingRings
          case .recognizing:
            self.recognitionOrbit
          case .polishing:
            self.polishingOrbit
          case .success:
            self.successRings
          case .idle:
            EmptyView()
          }
        }
      }
    }
    .frame(width: self.sizing.buttonWidth + self.extent * 2,
      height: self.sizing.buttonHeight + self.extent * 2)
  }

  private func outline(expansion: CGFloat) -> RoundedRectangle {
    RoundedRectangle(cornerRadius: self.sizing.cornerRadius + expansion, style: .continuous)
  }

  private func ring(expansion: CGFloat, color: Color, opacity: Double, width: CGFloat = 1.5) -> some View {
    self.outline(expansion: expansion)
      .stroke(color.opacity(opacity), lineWidth: width)
      .frame(width: self.sizing.buttonWidth + expansion * 2,
        height: self.sizing.buttonHeight + expansion * 2)
  }

  private var recordingRings: some View {
    ForEach(0..<3, id: \.self) { index in
      let travel = (self.time / 1.45 + Double(index) / 3).truncatingRemainder(dividingBy: 1)
      self.ring(expansion: 2 + CGFloat(travel) * max(0, self.extent - 2),
        color: MicPalette.gold, opacity: (1 - travel) * 0.65, width: 1.8)
    }
  }

  @ViewBuilder
  private var recognitionOrbit: some View {
    self.ring(expansion: self.extent * 0.42, color: self.accent, opacity: 0.2)
    self.outline(expansion: self.extent * 0.7)
      .trim(from: 0.05, to: 0.78)
      .stroke(self.accent, style: StrokeStyle(lineWidth: 2.5, lineCap: .round,
        dash: [7, 5], dashPhase: -CGFloat(self.time.truncatingRemainder(dividingBy: 10)) * 18))
      .frame(width: self.sizing.buttonWidth + self.extent * 1.4,
        height: self.sizing.buttonHeight + self.extent * 1.4)
  }

  @ViewBuilder
  private var polishingOrbit: some View {
    let breath = 0.5 + 0.5 * sin(self.time * 3)
    self.ring(expansion: self.extent * CGFloat(0.3 + breath * 0.2),
      color: self.accent, opacity: 0.25 + breath * 0.25)
    self.outline(expansion: self.extent * 0.82)
      .stroke((self.colorScheme == .dark ? MicPalette.paleOlive : MicPalette.olive).opacity(0.6),
        style: StrokeStyle(lineWidth: 1.4,
        dash: [2, 6], dashPhase: CGFloat(self.time.truncatingRemainder(dividingBy: 10)) * 12))
      .frame(width: self.sizing.buttonWidth + self.extent * 1.64,
        height: self.sizing.buttonHeight + self.extent * 1.64)
    if self.sizing.buttonHeight >= 70.kbScaled {
      ForEach(0..<3, id: \.self) { index in
        Circle()
          .fill(index == 0 ? MicPalette.gold
            : self.colorScheme == .dark ? MicPalette.paleOlive : MicPalette.olive)
          .frame(width: 4.kbScaled, height: 4.kbScaled)
          .offset(y: -(self.sizing.buttonHeight / 2 + self.extent * 0.8))
          .rotationEffect(.radians(self.time * 1.8 + Double(index) * 2 * .pi / 3))
      }
    }
  }

  private var successRings: some View {
    ForEach(0..<2, id: \.self) { index in
      let progress = min(1, max(0, self.successProgress * 1.3 - Double(index) * 0.22))
      self.ring(expansion: 2 + CGFloat(progress) * max(0, self.extent - 2),
        color: index == 0 ? self.accent : MicPalette.gold,
        opacity: (1 - progress) * 0.75, width: 2)
    }
  }
}

struct MicButtonWithPulse: View {
  let sizing: MicSizing
  let proxy: KeyboardProxy
  var reservesPulseSpace = true
  @ObservedObject var keyboardState: KeyboardState

  private var extent: CGFloat {
    // Standard layout already reserved this much room for the old pulse rings.
    // Compact layouts have only their existing six-point vertical padding.
    self.reservesPulseSpace ? self.sizing.pulseRingSpacing + 4.kbScaled : 4.kbScaled
  }

  var body: some View {
    MicAnimatedButton(sizing: self.sizing, proxy: self.proxy,
      keyboardState: self.keyboardState, haloExtent: self.extent)
      .overlay(alignment: .leading) {
        if self.keyboardState.showsMicHint {
          Image(systemName: "arrow.right")
            .font(.system(size: 24.kbScaled, weight: .semibold))
            .foregroundStyle(MicPalette.bronze)
            .alignmentGuide(.leading) { $0[.trailing] + MicHintArrow.gap }
            .allowsHitTesting(false)
            .accessibilityHidden(true)
        }
      }
      .frame(minHeight: self.reservesPulseSpace ? self.sizing.buttonHeight + self.extent * 2 : self.sizing.buttonHeight)
  }
}

struct MicButtonStyle: ButtonStyle {
  let width: CGFloat
  let height: CGFloat
  let cornerRadius: CGFloat
  var isRecording = false
  var isRecognizing = false
  var isSuccess = false
  var isPolishing = false
  @Environment(\.colorScheme) private var colorScheme
  @Environment(\.accessibilityReduceMotion) private var reduceMotion

  private var face: Color {
    if self.isRecording { return MicPalette.teal }
    if self.colorScheme == .dark {
      if self.isSuccess { return MicPalette.olive }
      if self.isPolishing { return Color(red: 0.14, green: 0.29, blue: 0.26) }
      if self.isRecognizing { return Color(red: 0.24, green: 0.19, blue: 0.13) }
      return MicPalette.night
    }
    if self.isSuccess || self.isPolishing { return MicPalette.paleOlive }
    return MicPalette.parchment
  }

  func makeBody(configuration: Configuration) -> some View {
    configuration.label
      .frame(width: self.width, height: self.height)
      .background {
        RoundedRectangle(cornerRadius: self.cornerRadius, style: .continuous)
          .fill(LinearGradient(colors: [self.face, self.face.opacity(0.88)],
            startPoint: .topLeading, endPoint: .bottomTrailing))
          .overlay {
            RoundedRectangle(cornerRadius: self.cornerRadius, style: .continuous)
              .strokeBorder((self.isRecording ? MicPalette.gold : MicPalette.bronze).opacity(0.7), lineWidth: 1.2)
          }
          .overlay {
            RoundedRectangle(cornerRadius: max(0, self.cornerRadius - 5), style: .continuous)
              .strokeBorder(MicPalette.gold.opacity(self.isRecording ? 0.3 : 0.2), lineWidth: 0.7)
              .padding(5)
          }
      }
      .shadow(color: MicPalette.teal.opacity(0.16), radius: 5, y: 3)
      .scaleEffect(configuration.isPressed ? 0.97 : 1)
      .animation(self.reduceMotion ? nil : .easeOut(duration: 0.12), value: configuration.isPressed)
  }
}
