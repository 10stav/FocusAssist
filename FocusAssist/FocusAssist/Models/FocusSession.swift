import Foundation
import SwiftData

/// One timer session. Saved when a session finishes or is abandoned.
@Model
final class FocusSession {
    var startDate: Date
    var plannedMinutes: Int
    var focusedSeconds: Int
    var completed: Bool
    var taskTitle: String?

    init(startDate: Date,
         plannedMinutes: Int,
         focusedSeconds: Int,
         completed: Bool,
         taskTitle: String? = nil) {
        self.startDate = startDate
        self.plannedMinutes = plannedMinutes
        self.focusedSeconds = focusedSeconds
        self.completed = completed
        self.taskTitle = taskTitle
    }
}
