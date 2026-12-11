import SwiftUI
import SwiftData

struct TasksView: View {
    @Environment(\.modelContext) private var modelContext
    @Query(sort: \TaskItem.createdAt) private var tasks: [TaskItem]
    @State private var newTitle = ""

    private var trimmed: String {
        newTitle.trimmingCharacters(in: .whitespacesAndNewlines)
    }

    var body: some View {
        NavigationStack {
            List {
                Section {
                    NavigationLink {
                        NotesView()
                    } label: {
                        Label("Notes", systemImage: "note.text")
                    }
                }

                Section {
                    HStack {
                        TextField("New task", text: $newTitle)
                            .onSubmit(addTask)
                        Button("Add", action: addTask)
                            .buttonStyle(.borderless)
                            .disabled(trimmed.isEmpty)
                    }
                }

                Section {
                    ForEach(tasks) { task in
                        Button {
                            task.isDone.toggle()
                        } label: {
                            Label {
                                Text(task.title)
                                    .strikethrough(task.isDone)
                                    .foregroundStyle(task.isDone ? Color.secondary : Color.primary)
                            } icon: {
                                Image(systemName: task.isDone ? "checkmark.circle.fill" : "circle")
                            }
                        }
                        .buttonStyle(.plain)
                    }
                    .onDelete(perform: delete)
                }
            }
            .navigationTitle("Tasks")
        }
    }

    private func addTask() {
        guard !trimmed.isEmpty else { return }
        modelContext.insert(TaskItem(title: trimmed))
        newTitle = ""
    }

    private func delete(at offsets: IndexSet) {
        for index in offsets {
            modelContext.delete(tasks[index])
        }
    }
}
