import SwiftUI

private struct PillContent: View {

  let showingMic: Bool
  let timeString: String

  var body: some View {
    Text(self.timeString)
      .font(Self.pillFont)
      .hidden()
      .overlay {
        if self.showingMic {
          Image(systemName: "mic.fill")
            .font(.system(size: Self.pillIconSize, weight: .semibold))
        } else {
          Text(self.timeString)
            .font(Self.pillFont)
        }
      }
      .foregroundStyle(.white)
      .padding(.horizontal, Self.pillPaddingH)
      .padding(.vertical, Self.pillPaddingV)
      .background(Color.orange, in: Capsule())
  }

  private static let pillFont = Font.system(size: 10, weight: .semibold)
  private static let pillIconSize: CGFloat = 10
  private static let pillPaddingH: CGFloat = 11
  private static let pillPaddingV: CGFloat = 5
}

struct SessionInfoView: View {

  var body: some View {
    ScrollView {
      self.composedText
        .onAppear { self.renderPill() }
        .onReceive(self.timer) { _ in
          self.showingMic.toggle()
          self.renderPill()
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .padding()
    }
    .navigationTitle("Active Session Info")
    .navigationBarTitleDisplayMode(.inline)
  }

  private static let toggleInterval: TimeInterval = 3
  private static let pillTrailingPad: CGFloat = 10

  private static let pillBaselineOffset: CGFloat = {
    let bodyFont = UIFont.preferredFont(forTextStyle: .body)
    let pillFont = UIFont.systemFont(ofSize: 10, weight: .semibold)
    let pillHeight = pillFont.lineHeight + 2 * 5
    return (bodyFont.ascender + bodyFont.descender - pillHeight) / 2
  }()

  private static let infoText = """
  橙色指示表示录音会话正在占用麦克风。为了让其他应用里的键盘能够发起录音，当前方案会持续维持该会话；未按住时不累积或保存音频，不能把它理解为麦克风已经关闭。

  按住键盘按钮才收集本次口述，松开后在本机识别、整理并填入当前输入框；移出按钮或离开输入框会取消。默认不保留录音历史。进程间传递的临时文本会在消费或取消时删除，并请求排除系统备份。

  会话失效时需要先打开主应用准备，再回输入框重新按住。当前原型尚未达到冷启动也无需切换的体验。可在主应用停止会话，或设置闲置自动结束时间。实际耗电和等待时间需在你的设备上测试。
  """

  @Environment(\.displayScale) private var displayScale

  @State private var showingMic = true
  @State private var pillImage: Image?

  private let timer = Timer
    .publish(every: Self.toggleInterval, on: .main, in: .common)
    .autoconnect()

  private var composedText: Text {
    if let image = self.pillImage {
      Text(image).baselineOffset(Self.pillBaselineOffset) + Text(Self.infoText)
    } else {
      Text(Self.infoText)
    }
  }

  @MainActor
  private func renderPill() {
    let timeString = Date.now.formatted(.dateTime.hour().minute())
    let content = PillContent(showingMic: self.showingMic, timeString: timeString)
      .padding(.trailing, Self.pillTrailingPad)
    let renderer = ImageRenderer(content: content)
    renderer.scale = self.displayScale
    if let uiImage = renderer.uiImage {
      self.pillImage = Image(uiImage: uiImage)
    }
  }
}
