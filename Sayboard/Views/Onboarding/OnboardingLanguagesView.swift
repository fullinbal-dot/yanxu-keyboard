import SwiftUI

struct OnboardingLanguagesView: View {
  let previousChoice: ModelVariant?
  @Binding var draft: OnboardingLanguageDraft
  let onChoose: (ModelVariant) -> Void

  init(previousChoice: ModelVariant?, draft: Binding<OnboardingLanguageDraft>,
       onContinue: @escaping (ModelVariant) -> Void) {
    self.previousChoice = previousChoice
    self._draft = draft
    self.onChoose = onContinue
  }

  var body: some View {
    OnboardingScreen {
      OnboardingHeader(title: "本地语音模型", subtitle: "使用已从电脑导入的语音模型。")
      Spacer(minLength: 24)
      OnboardingCard {
        VStack(spacing: 12) {
          if self.installedVariants.isEmpty {
            Text("设备上没有语音模型，请先从电脑导入。")
              .foregroundStyle(.secondary)
          } else {
            ForEach(self.installedVariants) { variant in
              Button {
                self.selectedVariant = variant
              } label: {
                HStack {
                  Text(verbatim: variant.displayName)
                    .foregroundStyle(.primary)
                  Spacer()
                  if self.selectedVariant == variant {
                    Image(systemName: "checkmark")
                      .foregroundStyle(Color.accentColor)
                  }
                }
              }
            }
          }
        }
        .padding(16)
      }
      .padding(.horizontal, 16)
      Spacer(minLength: 24)
    } actions: {
      OnboardingPrimaryButton(label: Text("Continue"), isEnabled: self.selectedVariant != nil) {
        guard let variant = self.selectedVariant else { return }
        self.downloadService.selectVariant(variant)
        self.onChoose(variant)
      }
    }
    .onAppear {
      self.downloadService.verifyExistingModels()
      if let previous = self.previousChoice, self.installedVariants.contains(previous) {
        self.selectedVariant = previous
      } else if self.installedVariants.contains(self.downloadService.selectedVariant) {
        self.selectedVariant = self.downloadService.selectedVariant
      } else {
        self.selectedVariant = self.installedVariants.first
      }
    }
  }

  @EnvironmentObject private var downloadService: ModelDownloadService
  @State private var selectedVariant: ModelVariant?

  private var installedVariants: [ModelVariant] {
    ModelVariant.allCases.filter { self.downloadService.isDownloaded($0) }
  }
}

struct OnboardingLanguageDraft: Equatable {
  var isLoaded = false
  var languages = [String]()
}
