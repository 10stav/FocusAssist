// This file (SettingsPage) is the Settings tab. SettingsView draws its 4 controls (the Default length slider, the Strict mode toggle, the Notify when a session ends toggle and the Theme picker) and saves each one's value on the phone with @AppStorage; other files only read those saved values. It also defines AppearanceMode, the 3 choices of the Theme picker.

import SwiftUI

// Shown when the user taps the Settings tab (RootView, FocusAssistApp.swift). Each control saves its value on the phone with @AppStorage under a key name (it stays saved after the app closes), and other files read the same key: "defaultMinutes" is read by HomeView (FocusPage.swift), which resets the timer length when it changes, and by SessionViewModel.init() (FocusPage.swift), which uses it as the starting length when the app launches; "strictMode" is read by SessionView (FocusPage.swift), which resets the running session if the user leaves the app; "notificationsEnabled" is read by SessionView, which passes it to SessionViewModel.start() (FocusPage.swift) to decide whether NotificationService.scheduleSessionEnd(after:) (FocusPage.swift) is called; "appearance" is read by RootView (FocusAssistApp.swift).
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
                        // The slider works with decimal numbers (Double) but the saved value is a whole number (Int), so this Binding converts in both directions: reading turns the saved Int into a Double for the slider, and writing turns the slider's Double back into an Int. It moves in steps of 5 from 5 to 120 minutes.
                        Slider(value: Binding(get: { Double(defaultMinutes) },
                                              set: { defaultMinutes = Int($0) }),
                               in: 5...120, step: 5)
                    }
                    // When on, SessionView (FocusPage.swift) calls vm.reset() and closes the session screen the moment the app goes to the background, which saves that session as not completed (unless fewer than 10 seconds had passed).
                    Toggle("Strict mode", isOn: $strictMode)
                } header: {
                    Text("Sessions")
                } footer: {
                    Text("Strict mode resets the timer if you leave the app. Turn it off to let the timer keep running in the background.")
                }

                Section("Notifications") {
                    // When on, SessionView passes true to SessionViewModel.start() (FocusPage.swift) so a "Session complete" notification is scheduled for when the timer ends.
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

// The 3 theme choices shown in SettingsView's Theme picker. When the user picks one, the picker saves that case's raw text ("system", "light" or "dark") under the key "appearance". `label` is the name shown in the picker, and `scheme` is what RootView (FocusAssistApp.swift) hands to .preferredColorScheme to change the app's look.
/// Theme choice stored in Settings (raw value is saved with @AppStorage).
enum AppearanceMode: String, CaseIterable, Identifiable {
    case system, light, dark

    var id: String { rawValue }

    var label: String {
        switch self {
        case .system: return "System"
        case .light: return "Light"
        case .dark: return "Dark"
        }
    }

    /// nil means "follow the system setting".
    var scheme: ColorScheme? {
        switch self {
        case .system: return nil
        case .light: return .light
        case .dark: return .dark
        }
    }
}
