import SwiftUI

struct LLMModelsSection: View {
  var body: some View {
    Group {
      if self.installedVariants.isEmpty {
        Text("设备上没有文字模型，请从电脑导入。")
          .foregroundStyle(.secondary)
      } else {
        ForEach(self.installedVariants) { variant in
          Button {
            self.llmDownloadService.selectVariant(variant)
            SharedSettings().llmEnabled = true
          } label: {
            HStack {
              Text(verbatim: variant.displayName)
                .foregroundStyle(.primary)
              Spacer()
              if self.llmDownloadService.selectedVariant == variant {
                Image(systemName: "checkmark")
                  .foregroundStyle(Color.accentColor)
              }
            }
          }
        }
      }
    }
    .onAppear { self.llmDownloadService.verifyExistingModels() }
  }

  @EnvironmentObject private var llmDownloadService: LLMDownloadService

  private var installedVariants: [LLMModelVariant] {
    LLMModelVariant.allCases.filter { self.llmDownloadService.isDownloaded($0) }
  }
}
