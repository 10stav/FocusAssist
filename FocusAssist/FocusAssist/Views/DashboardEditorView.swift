import SwiftUI

/// Sheet where the user adds, removes and rearranges dashboard cards.
struct DashboardEditorView: View {
    @Environment(\.dismiss) private var dismiss
    @AppStorage(DashboardModule.storageKey) private var modulesRaw = DashboardModule.defaultRaw

    /// Changes each time a card is added, so the list is rebuilt and the new
    /// row gets its delete and reorder controls straight away.
    @State private var addCount = 0
    @State private var editMode: EditMode = .active

    private var enabled: [DashboardModule] { DashboardModule.parse(modulesRaw) }
    private var available: [DashboardModule] {
        DashboardModule.allCases.filter { !enabled.contains($0) }
    }

    var body: some View {
        NavigationStack {
            List {
                Section("On your dashboard") {
                    ForEach(enabled) { module in
                        Label(module.title, systemImage: module.icon)
                    }
                    .onMove { from, to in
                        var list = enabled
                        list.move(fromOffsets: from, toOffset: to)
                        modulesRaw = DashboardModule.encode(list)
                    }
                    .onDelete { offsets in
                        var list = enabled
                        list.remove(atOffsets: offsets)
                        modulesRaw = DashboardModule.encode(list)
                    }
                }

                if !available.isEmpty {
                    Section("Add") {
                        ForEach(available) { module in
                            Button {
                                modulesRaw = DashboardModule.encode(enabled + [module])
                                addCount += 1
                            } label: {
                                Label("Add \(module.title)", systemImage: "plus.circle")
                            }
                        }
                    }
                }
            }
            .id(addCount)
            .environment(\.editMode, $editMode)
            .navigationTitle("Customize")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .confirmationAction) {
                    Button("Done") { dismiss() }
                }
            }
        }
    }
}
