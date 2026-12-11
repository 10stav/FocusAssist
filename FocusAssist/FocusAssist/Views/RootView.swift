import SwiftUI

struct RootView: View {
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
