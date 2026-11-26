import SwiftUI

struct LLMSettingsView: View {
  var body: some View {
    Form {
      Section {
        Toggle("语音自动整理", isOn: self.$llmEnabled)
          .disabled(!self.llmDownloadService.hasUsableModel)
      } footer: {
        Text("松开录音后，在本机整理本次口述并输入。整理失败时输入原文。")
      }
      Section("本地文字模型") {
        LLMModelsSection()
      }
    }
    .navigationTitle("语音自动整理")
    .navigationBarTitleDisplayMode(.inline)
  }

  @EnvironmentObject private var llmDownloadService: LLMDownloadService
  @AppStorage(SharedKey.llmEnabled, store: UserDefaults(suiteName: AppGroup.identifier))
  private var llmEnabled = true
}
