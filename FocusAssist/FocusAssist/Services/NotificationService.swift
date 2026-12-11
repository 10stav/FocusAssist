import Foundation
import UserNotifications

/// Local notification fired when a session ends (useful when Strict mode is off
/// and the user leaves the app).
enum NotificationService {
    static let identifier = "focusassist.sessionEnd"

    static func requestAuthorization() async -> Bool {
        let center = UNUserNotificationCenter.current()
        return (try? await center.requestAuthorization(options: [.alert, .sound])) ?? false
    }

    static func scheduleSessionEnd(after seconds: TimeInterval) {
        let content = UNMutableNotificationContent()
        content.title = "Session complete"
        content.body = "You stayed with it. Nice work."
        content.sound = .default

        let trigger = UNTimeIntervalNotificationTrigger(timeInterval: max(1, seconds), repeats: false)
        let request = UNNotificationRequest(identifier: identifier, content: content, trigger: trigger)
        UNUserNotificationCenter.current().add(request)
    }

    static func cancel() {
        UNUserNotificationCenter.current().removePendingNotificationRequests(withIdentifiers: [identifier])
    }
}
