import SwiftUI

struct OnboardingModelStatusView: View {
  let variant: ModelVariant
  var modelLabel: Text?
  var alignment = HorizontalAlignment.leading

  var body: some View {
    HStack(spacing: 10) {
      if self.downloadService.isDownloaded(self.variant) {
        SetupCompletedMark()
        Text("\(self.variant.displayName) 已在设备上")
      } else {
        Text("设备上没有所选语音模型，请从电脑导入。")
      }
    }
    .font(.subheadline)
    .foregroundStyle(.secondary)
    .frame(maxWidth: .infinity, minHeight: 44,
      alignment: Alignment(horizontal: self.alignment, vertical: .center))
    .padding(.horizontal, 16)
  }

  @EnvironmentObject private var downloadService: ModelDownloadService
}
