// This file (TasksPage) is the Tasks tab (TasksView) and the Notes screen opened from its Notes row (NotesView), plus the two classes whose objects are the saved tasks and notes (TaskItem and NoteItem). Other files read them too: HomeView's Task picker (FocusPage.swift) lists the open tasks, and SessionViewModel.buildQuoteContext() (FocusPage.swift) and ForYouView.load() (QuotesPage.swift) take the words from the notes and open tasks so that QuotePool.score (APICalls.swift) can rank quotes containing those words higher; ForYouView.load() also gives them to OpenLibraryService.query(from:) (APICalls.swift) to build the book search.

import Foundation
import SwiftData
import SwiftUI

// Shown when the user taps the Tasks tab (RootView, FocusAssistApp.swift). @Query loads every TaskItem from the database (oldest first) and redraws the list automatically whenever one is added, changed or deleted; `modelContext` is how this page writes those changes. The page has a "Notes" row that opens NotesView (below, this file), a text field with an Add button that calls addTask(), and the task list: tapping a task flips its isDone (checkmark and strike-through) and swiping a task left deletes it through delete(at:). Open (not done) tasks are read by HomeView's Task picker (FocusPage.swift), so the user can attach one to a session, and by ForYouView (QuotesPage.swift) and SessionViewModel.buildQuoteContext() (FocusPage.swift), which pass the task titles to QuoteContext.make (APICalls.swift); it keeps the words longer than 3 letters, and QuotePool.score (APICalls.swift) gives a quote 2 points for each of those words it contains, so quotes containing them are picked first.
struct TasksView: View {
    @Environment(\.modelContext) private var modelContext
    @Query(sort: \TaskItem.createdAt) private var tasks: [TaskItem]
    @State private var newTitle = ""

    // The text field's contents with spaces and blank lines cut off both ends. The Add button stays disabled while this is empty, so a task can't be blank.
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

    // Runs when the user taps Add or presses return in the text field. Saves a new TaskItem to the database using the trimmed text, then clears the text field.
    private func addTask() {
        guard !trimmed.isEmpty else { return }
        modelContext.insert(TaskItem(title: trimmed))
        newTitle = ""
    }

    // Runs when the user swipes a task and taps Delete. `offsets` is the position(s) of the swiped row(s) in the list, and this removes the matching TaskItem(s) from the database.
    private func delete(at offsets: IndexSet) {
        for index in offsets {
            modelContext.delete(tasks[index])
        }
    }
}

// Shown when the user taps "Notes" in TasksView (above, this file). @Query loads every NoteItem from the database, newest first. The user types in the text box and taps "Save note" (addNote()), which saves a NoteItem; swiping a note deletes it (delete(at:)). The note text is not displayed anywhere else; it is used to choose quotes and reading suggestions: SessionViewModel.buildQuoteContext() (FocusPage.swift) and ForYouView.load() (QuotesPage.swift) send it to QuoteContext.make (APICalls.swift), which keeps its words longer than 3 letters so QuotePool.score (APICalls.swift) can give a quote 2 points for every one of those words it contains; ForYouView.load() also sends the 3 newest notes to OpenLibraryService.query(from:) (APICalls.swift), which builds the book search from their words. When there are no notes, the "No notes yet" message is drawn over the list by .overlay.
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

    // Runs when the user taps "Save note". Saves a new NoteItem with the trimmed text to the database, then clears the text box.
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

// One object of this class is one saved task. @Model tells SwiftData to store objects of this class in the on-device database (created by .modelContainer in FocusAssistApp.swift). TasksView.addTask() creates one and saves it with modelContext.insert(...); `isDone` is flipped when the user taps the task, and `createdAt` is what the task list is sorted by.
/// A short to-do item the user can attach to a session.
@Model
final class TaskItem {
    var title: String
    var isDone: Bool
    var createdAt: Date

    init(title: String, isDone: Bool = false, createdAt: Date = .now) {
        self.title = title
        self.isDone = isDone
        self.createdAt = createdAt
    }
}

// One object of this class is one saved note. @Model tells SwiftData to store objects of this class in the on-device database (created by .modelContainer in FocusAssistApp.swift). NotesView.addNote() creates one and saves it with modelContext.insert(...), and `createdAt` is what the notes list is sorted by (newest first).
/// A free-form note. Notes help pick quotes and reading suggestions that apply to the user.
@Model
final class NoteItem {
    var text: String
    var createdAt: Date

    init(text: String, createdAt: Date = .now) {
        self.text = text
        self.createdAt = createdAt
    }
}
