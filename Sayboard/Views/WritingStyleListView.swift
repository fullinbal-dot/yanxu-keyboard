import SwiftUI

/// Local styles only. App Store lookup and remote icon fetching are removed.
struct WritingStyleListView: View {
  var body: some View {
    List {
      Section("Default Style") {
        Button {
          self.showDefaultStylePicker = true
        } label: {
          LabeledContent("All Apps") {
            Text(LocalizedStringKey(self.defaultStyle.displayNameKey))
          }
        }
      }
      if !self.entries.isEmpty {
        Section("Configured earlier") {
          ForEach(self.entries) { entry in
            Button {
              self.editingEntry = entry
            } label: {
              Label(entry.name, systemImage: "app")
            }
          }
          .onDelete { offsets in
            for offset in offsets { self.store.removeEntry(bundleId: self.entries[offset].bundleId) }
            self.entries = self.store.loadEntries()
          }
        }
      }
    }
    .navigationTitle("Writing Style")
    .navigationBarTitleDisplayMode(.inline)
    .sheet(isPresented: self.$showDefaultStylePicker) {
      DefaultStylePickerView(selectedStyle: Binding(
        get: { self.defaultStyle },
        set: { self.defaultStyle = $0; self.settings.defaultWritingStyle = $0 }
      ))
    }
    .sheet(item: self.$editingEntry, onDismiss: { self.entries = self.store.loadEntries() }) { entry in
      StyleSelectionView(appName: entry.name, bundleId: entry.bundleId,
        currentStyle: self.store.style(for: entry.bundleId)) {
        self.entries = self.store.loadEntries()
      }
    }
    .onAppear {
      self.entries = self.store.loadEntries()
      self.defaultStyle = self.settings.defaultWritingStyle
    }
  }

  @State private var entries = [AppStyleEntry]()
  @State private var showDefaultStylePicker = false
  @State private var editingEntry: AppStyleEntry?
  @State private var defaultStyle = WritingStyle.formal
  private let store = AppStyleStore()
  private let settings = SharedSettings()
}
