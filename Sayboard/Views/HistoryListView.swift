import SwiftUI

struct HistoryListView: View {

  var body: some View {
    self.recordsList
      .overlay {
        if self.records.isEmpty, !self.showsSetupCard { self.emptyState }
      }
      .navigationTitle("文字历史")
      .onAppear { self.loadRecordsIfChanged() }
      .onChange(of: self.setupChecklist) { OnboardingRecordStore().forgetFinishedPostponements(self.setupChecklist) }
      .onChange(of: self.speechService.historySaveGeneration) {
        self.loadRecords()
      }
  }

  @EnvironmentObject private var speechService: SpeechRecognitionService
  @EnvironmentObject private var permissionService: PermissionService
  @AppStorage(SharedKey.hasCompletedOnboarding) private var hasCompletedOnboarding = false
  @AppStorage(SharedKey.hasUsableModel, store: UserDefaults(suiteName: AppGroup.identifier))
  private var hasUsableModel = false
  @State private var records = [HistoryRecord]()
  @State private var loadedModificationDate: Date?

  private let store = HistoryStore.shared

  private var setupChecklist: SetupChecklist {
    SetupChecklist(permissions: self.permissionService, hasUsableModel: self.hasUsableModel)
  }

  private var showsSetupCard: Bool {
    self.hasCompletedOnboarding && !self.setupChecklist.isComplete
  }

  private var emptyState: some View {
    ContentUnavailableView {
      Label {
        Text("暂无文字历史")
      } icon: {
        Image("tab-history")
          .resizable()
          .frame(width: 48, height: 48)
      }
    } description: {
      Text("语音输入后的文字会保存在这里。")
    }
  }

  private var privacyHeader: some View {
    HStack(spacing: 10) {
      Image(systemName: "lock.fill")
        .font(.title3)
        .foregroundStyle(.green)
      Text("识别与整理在本机完成。历史只保存文字，默认保留一周，不保存录音。")
      .font(.subheadline.weight(.medium))
    }
    .frame(maxWidth: .infinity, alignment: .leading)
    .padding(12)
    .background(Color.green.opacity(0.12))
    .clipShape(RoundedRectangle(cornerRadius: 10))
    .padding(.horizontal)
    .padding(.top, 12)
    .padding(.bottom, 4)
  }

  private var recordsList: some View {
    ScrollView {
      LazyVStack(spacing: 0) {
        if self.showsSetupCard {
          SetupCardView(checklist: self.setupChecklist)
            .historyCard()
        }
        self.privacyHeader
        ForEach(self.records) { record in
          VStack(spacing: 0) {
            if record.id != self.records.first?.id {
              Divider()
            }
            HistoryRowView(record: record) {
              self.deleteRecord(id: record.id)
            }
            .padding(.horizontal)
            .padding(.vertical, 18)
          }
        }
      }
    }
  }

  private func loadRecordsIfChanged() {
    guard self.store.historyModificationDate() != self.loadedModificationDate else { return }
    self.loadRecords()
  }

  private func loadRecords() {
    let modified = self.store.historyModificationDate()
    guard let records = try? self.store.readRecords() else { return }
    self.records = records
    self.loadedModificationDate = modified
  }

  private func deleteRecord(id: UUID) {
    self.store.deleteRecord(id: id)
    withAnimation(.easeInOut(duration: 0.35)) {
      self.records.removeAll { $0.id == id }
    }
  }

}

extension View {
  fileprivate func historyCard() -> some View {
    self
      .padding(.horizontal, 16)
      .padding(.vertical, 14)
      .background(Color(.secondarySystemBackground), in: RoundedRectangle(cornerRadius: 20, style: .continuous))
      .padding(.horizontal)
      .padding(.top, 12)
  }
}
