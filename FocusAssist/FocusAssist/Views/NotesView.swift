import SwiftUI
import SwiftData

struct NotesView: View {
    @Environment(\.modelContext) private var modelContext
    @Query(sort: \NoteItem.createdAt, order: .reverse) private var notes: [NoteItem]
    @State private var draft = ""

    private var trimmed: String {
        draft.trimmingCharacters(in: .whitespacesAndNewlines)
    }

    var body: some View {
        List {
            Section {
                TextField("What's on your mind, or what do you need to hear?",
                          text: $draft, axis: .vertical)
                    .lineLimit(1...4)
                Button("Save note", action: addNote)
                    .buttonStyle(.borderless)
                    .disabled(trimmed.isEmpty)
            } footer: {
                Text("Notes help pick quotes and reading suggestions that apply to you.")
            }

            Section {
                ForEach(notes) { note in
                    Text(note.text)
                }
                .onDelete(perform: delete)
            }
        }
        .overlay {
            if notes.isEmpty {
                ContentUnavailableView("No notes yet",
                                       systemImage: "note.text",
                                       description: Text("Write what you're working through. It shapes your quotes."))
                    .allowsHitTesting(false)
            }
        }
        .navigationTitle("Notes")
    }

    private func addNote() {
        guard !trimmed.isEmpty else { return }
        modelContext.insert(NoteItem(text: trimmed))
        draft = ""
    }

    private func delete(at offsets: IndexSet) {
        for index in offsets {
            modelContext.delete(notes[index])
        }
    }
}
