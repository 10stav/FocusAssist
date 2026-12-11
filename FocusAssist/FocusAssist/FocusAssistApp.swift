import SwiftUI
import SwiftData

@main
struct FocusAssistApp: App {
    var body: some Scene {
        WindowGroup {
            RootView()
        }
        .modelContainer(for: [FocusSession.self, TaskItem.self, FavoriteQuote.self, NoteItem.self])
    }
}
