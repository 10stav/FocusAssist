import SwiftUI

struct SettingsView: View {
    @AppStorage("defaultMinutes") private var defaultMinutes = 25
    @AppStorage("strictMode") private var strictMode = true
    @AppStorage("notificationsEnabled") private var notificationsEnabled = true
    @AppStorage("appearance") private var appearance = AppearanceMode.system.rawValue

    var body: some View {
        NavigationStack {
            Form {
                Section {
                    VStack(alignment: .leading) {
                        Text("Default length: \(defaultMinutes) min")
                        Slider(value: Binding(get: { Double(defaultMinutes) },
                                              set: { defaultMinutes = Int($0) }),
                               in: 5...120, step: 5)
                    }
                    Toggle("Strict mode", isOn: $strictMode)
                } header: {
                    Text("Sessions")
                } footer: {
                    Text("Strict mode resets the timer if you leave the app. Turn it off to let the timer keep running in the background.")
                }

                Section("Notifications") {
                    Toggle("Notify when a session ends", isOn: $notificationsEnabled)
                }

                Section("Appearance") {
                    Picker("Theme", selection: $appearance) {
                        ForEach(AppearanceMode.allCases) { mode in
                            Text(mode.label).tag(mode.rawValue)
                        }
                    }
                }
            }
            .navigationTitle("Settings")
        }
    }
}
