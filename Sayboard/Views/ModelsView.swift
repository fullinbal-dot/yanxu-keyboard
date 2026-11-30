import SwiftUI

enum ModelTab: String, CaseIterable {
  case speechRecognition
  case textProcessing

  static let storageKey = "modelsTab"
}

struct ModelsView: View, Equatable {
  var body: some View {
    Form {
      Section("语音识别") {
        Button {
          let settings = SharedSettings()
          settings.standaloneSpeechBackend = .audio8
          settings.synchronize()
          self.speechBackend = .audio8
        } label: {
          HStack {
            Text(verbatim: "Audio8-ASR-0.1B · CPU")
              .foregroundStyle(.primary)
            Spacer()
            if self.speechBackend == .audio8 {
              Image(systemName: "checkmark").foregroundStyle(Color.accentColor)
            }
          }
        }
        if self.installedVariants.isEmpty {
          Text(verbatim: "设备上没有可切换的 SenseVoice 模型。")
            .foregroundStyle(.secondary)
        } else {
          ForEach(self.installedVariants) { variant in
            Button {
              self.downloadService.selectVariant(variant)
              let settings = SharedSettings()
              settings.standaloneSpeechBackend = .senseVoice
              settings.synchronize()
              self.speechBackend = .senseVoice
            } label: {
              HStack {
                Text(verbatim: variant.displayName)
                  .foregroundStyle(.primary)
                Spacer()
                if self.speechBackend == .senseVoice && self.downloadService.selectedVariant == variant {
                  Image(systemName: "checkmark")
                    .foregroundStyle(Color.accentColor)
                }
              }
            }
          }
        }
      }
      Section("文字整理") {
        LLMModelsSection()
      }
    }
    .navigationTitle("本地模型")
    .onAppear {
      self.downloadService.verifyExistingModels()
      self.speechBackend = SharedSettings().standaloneSpeechBackend
    }
  }

  nonisolated static func ==(_: Self, _: Self) -> Bool { true }

  @EnvironmentObject private var downloadService: ModelDownloadService
  @State private var speechBackend = SharedSettings().standaloneSpeechBackend

  private var installedVariants: [ModelVariant] {
    ModelVariant.allCases.filter { $0.engine == .senseVoice && self.downloadService.isDownloaded($0) }
  }
}
