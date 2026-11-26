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
        if self.installedVariants.isEmpty {
          Text("设备上没有语音模型，请从电脑导入。")
            .foregroundStyle(.secondary)
        } else {
          ForEach(self.installedVariants) { variant in
            Button {
              self.downloadService.selectVariant(variant)
            } label: {
              HStack {
                Text(verbatim: variant.displayName)
                  .foregroundStyle(.primary)
                Spacer()
                if self.downloadService.selectedVariant == variant {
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
    .onAppear { self.downloadService.verifyExistingModels() }
  }

  nonisolated static func ==(_: Self, _: Self) -> Bool { true }

  @EnvironmentObject private var downloadService: ModelDownloadService

  private var installedVariants: [ModelVariant] {
    ModelVariant.allCases.filter { self.downloadService.isDownloaded($0) }
  }
}
