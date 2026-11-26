
import SwiftUI

struct OnboardingKeyboardView: View {

  let advancesWhenReady: Bool
  let onContinue: () -> Void

  var body: some View {
    OnboardingScreen {
      OnboardingHeader(
        title: "启用并验证键盘",
        subtitle: "先在系统设置开启键盘与完全访问，再使用下方输入框确认。开关已开时无需反复关闭、开启。",
      )
      Spacer(minLength: Self.sectionSpacing)
      if self.isReady {
        self.readyCard
      } else {
        self.verificationProbe
        FullAccessTutorialView(reservesFullHeight: true)
      }
      Spacer(minLength: Self.sectionSpacing)
    } actions: {
      if self.isReady {
        OnboardingPrimaryButton(label: Text("Continue"), action: self.onContinue)
      } else {
        OnboardingPrimaryButton(label: Text("验证已开启的键盘")) {
          self.permissionService.beginFullAccessVerification()
          self.probeFocused = true
        }
        OnboardingSecondaryButton(title: "Open Settings") {
          self.pipTutorialService.playTutorial(.fullAccess, language: self.appLanguage, thenOpenSettings: true)
        }
      }
    }
    .onChange(of: self.isReady) { _, isReady in
      if isReady { self.onContinue() }
    }
    .task {
      self.permissionService.beginFullAccessVerification()
      await self.advanceIfAlreadyReady()
    }
    .onDisappear { self.permissionService.endFullAccessVerification() }
  }

  private static let sectionSpacing: CGFloat = 24
  private static let readyRowHeight: CGFloat = 52
  private static let readyCardPause = Duration.seconds(1)

  @EnvironmentObject private var permissionService: PermissionService
  @EnvironmentObject private var pipTutorialService: PiPTutorialService
  @AppStorage(SharedKey.appLanguage) private var appLanguage = AppLanguageConfig.fallback
  @State private var probeText = ""
  @FocusState private var probeFocused: Bool

  private var isReady: Bool {
    self.permissionService.isKeyboardAdded && self.permissionService.hasFullAccess
  }

  private var verificationProbe: some View {
    VStack(alignment: .leading, spacing: 10) {
      Text("开关已开启但仍未确认？")
        .font(.headline)
      Text("轻点下面的输入框，长按键盘上的 🌐，选择“言序”。应用会通过实际键盘确认权限，无需输入文字。")
        .font(.subheadline)
        .foregroundStyle(.secondary)
      TextField("轻点这里唤出键盘进行验证", text: self.$probeText)
        .focused(self.$probeFocused)
        .textFieldStyle(.roundedBorder)
        .textInputAutocapitalization(.never)
        .autocorrectionDisabled()
      Button("重新检测") { self.permissionService.beginFullAccessVerification() }
        .font(.subheadline)
    }
    .padding(16)
    .background(.background, in: RoundedRectangle(cornerRadius: 16))
    .padding(.horizontal, 16)
    .onDisappear { self.probeText = "" }
  }

  private var readyCard: some View {
    OnboardingCard {
      HStack(spacing: 12) {
        SetupCompletedMark()
        Text("The keyboard and Full Access are on")
        Spacer(minLength: 0)
      }
      .padding(.horizontal, 16)
      .frame(minHeight: Self.readyRowHeight)
    }
    .padding(.horizontal, 16)
  }

  private func advanceIfAlreadyReady() async {
    guard self.advancesWhenReady, self.isReady else { return }
    try? await Task.sleep(for: Self.readyCardPause)
    guard !Task.isCancelled, self.isReady else { return }
    self.onContinue()
  }

}
