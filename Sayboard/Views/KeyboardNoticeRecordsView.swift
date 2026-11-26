import SwiftUI

struct KeyboardNoticeRecordsView: View {
  @State private var records = [KeyboardNotice.Record]()

  var body: some View {
    List {
      if self.records.isEmpty {
        Text("暂无运行记录")
          .foregroundStyle(.secondary)
      }
      ForEach(self.records) { record in
        VStack(alignment: .leading, spacing: 6) {
          Text(verbatim: record.notice.message)
          Text(verbatim: record.time)
            .font(.caption)
            .foregroundStyle(.secondary)
        }
      }
    }
    .navigationTitle("运行记录")
    .onAppear { self.records = KeyboardNotice.readRecords() }
    .refreshable { self.records = KeyboardNotice.readRecords() }
  }
}
