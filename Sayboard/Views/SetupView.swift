import SwiftUI

struct SetupView: View {

  var body: some View {
    Form {
      Section {
        self.microphoneRow
        self.tutorialRow(
          "Add Altboard Keyboard",
          systemImage: "keyboard",
          isDone: self.checklist.keyboardAdded,
          video: .addKeyboard,
        )
        self.tutorialRow(
          "Allow Full Access for Keyboard",
          systemImage: "lock.open",
          isDone: self.checklist.fullAccessGranted,
          video: .fullAccess,
        )
        self.modelRow
      } footer: {
        if !self.checklist.isComplete {
          Text("Altboard won’t work until these settings are configured")
        }
      }
      Section {
        Text("轻点输入框，长按键盘上的 🌐，选择“言序”。应用会通过实际键盘确认权限，无需输入文字。")
          .font(.subheadline)
          .foregroundStyle(.secondary)
        TextField("轻点这里唤出键盘进行验证", text: self.$probeText)
          .focused(self.$probeFocused)
          .textInputAutocapitalization(.never)
          .autocorrectionDisabled()
        Button("验证已开启的键盘") {
          self.permissionService.beginFullAccessVerification()
          self.probeFocused = true
        }
      } header: {
        Text("验证已开启的键盘")
      } footer: {
        Text("系统开关已开启时，无需反复关闭、开启。此输入框的内容不会保存。")
      }
    }
    .navigationTitle("Setup")
    .navigationBarTitleDisplayMode(.inline)
    .navigationDestination(isPresented: self.$showsModels) {
      ModelsView()
    }
    .onAppear { self.permissionService.refreshAll() }
    .onDisappear {
      self.permissionService.endFullAccessVerification()
      self.probeText = ""
    }
  }

  private static let defaultLanguage = AppLanguageConfig.fallback

  @AppStorage(SharedKey.appLanguage) private var selectedAppLanguage = defaultLanguage
  @AppStorage(SharedKey.hasUsableModel, store: UserDefaults(suiteName: AppGroup.identifier))
  private var hasUsableModel = false
  @SceneStorage(ModelTab.storageKey) private var modelsTab = ModelTab.speechRecognition
  @EnvironmentObject private var permissionService: PermissionService
  @EnvironmentObject private var pipTutorialService: PiPTutorialService
  @State private var showsModels = false
  @State private var probeText = ""
  @FocusState private var probeFocused: Bool

  private var checklist: SetupChecklist {
    SetupChecklist(permissions: self.permissionService, hasUsableModel: self.hasUsableModel)
  }

  @ViewBuilder
  private var microphoneRow: some View {
    if self.checklist.microphoneGranted {
      SetupDoneRow(title: "Allow Microphone Access", systemImage: "mic")
    } else {
      Button {
        self.permissionService.refreshMicrophoneState()
        if self.permissionService.microphoneState == .undetermined {
          self.permissionService.requestMicrophonePermission()
        } else if self.permissionService.microphoneState == .denied {
          self.pipTutorialService.playTutorial(.microphone, language: self.selectedAppLanguage, thenOpenSettings: true)
        }
      } label: {
        Label("Allow Microphone Access", systemImage: "mic.slash")
      }
    }
  }

  @ViewBuilder
  private var modelRow: some View {
    if self.hasUsableModel {
      SetupDoneRow(title: "本地语音模型", systemImage: "externaldrive")
    } else {
      Button {
        self.modelsTab = .speechRecognition
        self.showsModels = true
      } label: {
        Label("本地模型", systemImage: "externaldrive")
      }
    }
  }

  @ViewBuilder
  private func tutorialRow(
    _ title: LocalizedStringKey,
    systemImage: String,
    isDone: Bool,
    video: TutorialVideo,
  ) -> some View {
    if isDone {
      SetupDoneRow(title: title, systemImage: systemImage)
    } else {
      Button {
        self.pipTutorialService.playTutorial(video, language: self.selectedAppLanguage, thenOpenSettings: true)
      } label: {
        Label(title, systemImage: systemImage)
      }
    }
  }
}

struct SetupCompletedMark: View {
  var body: some View {
    Image(systemName: "checkmark")
      .fontWeight(.semibold)
      .foregroundStyle(.green)
      .accessibilityLabel(Text("Completed"))
  }
}

private struct SetupDoneRow: View {
  let title: LocalizedStringKey
  let systemImage: String

  var body: some View {
    HStack {
      Label(self.title, systemImage: self.systemImage)
      Spacer()
      SetupCompletedMark()
    }
    .accessibilityElement(children: .combine)
  }
}

extension SetupChecklist {
  @MainActor
  init(permissions: PermissionService, hasUsableModel: Bool) {
    self.init(
      microphoneGranted: permissions.microphoneState == .granted,
      keyboardAdded: permissions.isKeyboardAdded,
      fullAccessGranted: permissions.hasFullAccess,
      hasUsableModel: hasUsableModel,
    )
  }
}
