// This file (FocusAssistApp) holds the first code iOS runs when the user opens the app: FocusAssistApp opens the app window and creates the saved-data database, and RootView draws the 5 tabs along the bottom of the screen, each of which shows a page defined in its own file (FocusPage, TasksPage, HistoryPage, QuotesPage, SettingsPage).

import SwiftData
import SwiftUI

// When the user opens the app, iOS runs this struct first (@main marks it as the starting point) and shows RootView (below, this file) in the app window. .modelContainer(...) creates the on-device SwiftData database that saves the 4 kinds of saved data: FocusSession (HistoryPage.swift), TaskItem and NoteItem (TasksPage.swift) and FavoriteQuote (QuotesPage.swift). The pages that use saved data (all except SettingsView in SettingsPage.swift, which only uses @AppStorage) read it with @Query and add or delete records with `modelContext`, and both work only because of this line.
@main
struct FocusAssistApp: App {
    var body: some Scene {
        WindowGroup {
            RootView()
        }
        .modelContainer(for: [FocusSession.self, TaskItem.self, FavoriteQuote.self, NoteItem.self])
    }
}

// Shown by FocusAssistApp (above) as soon as the app opens. It is the row of 5 tabs at the bottom of the screen; tapping a tab shows that tab's page: Focus shows HomeView (FocusPage.swift), Tasks shows TasksView (TasksPage.swift), History shows HistoryView (HistoryPage.swift), Quotes shows QuotesView (QuotesPage.swift), Settings shows SettingsView (SettingsPage.swift).
struct RootView: View {
    // Reads the Light/Dark/System choice the user saved with the Theme picker in SettingsView (SettingsPage.swift) under the key "appearance". .preferredColorScheme below applies it to the whole app: AppearanceMode.scheme (SettingsPage.swift) turns the saved text into light, dark, or nil (nil = follow the phone's setting).
    @AppStorage("appearance") private var appearance = AppearanceMode.system.rawValue

    var body: some View {
        TabView {
            HomeView()
                .tabItem { Label("Focus", systemImage: "hourglass") }
            TasksView()
                .tabItem { Label("Tasks", systemImage: "checklist") }
            HistoryView()
                .tabItem { Label("History", systemImage: "chart.bar.xaxis") }
            QuotesView()
                .tabItem { Label("Quotes", systemImage: "quote.bubble") }
            SettingsView()
                .tabItem { Label("Settings", systemImage: "gearshape") }
        }
        .preferredColorScheme(AppearanceMode(rawValue: appearance)?.scheme)
    }
}
