import Foundation

/// Numbers for the dashboard cards, worked out from the saved sessions.
enum FocusStats {
    static func streak(_ sessions: [FocusSession]) -> Int {
        let cal = Calendar.current
        let days = Set(sessions.filter { $0.completed }.map { cal.startOfDay(for: $0.startDate) })
        var day = cal.startOfDay(for: .now)
        if !days.contains(day), let yesterday = cal.date(byAdding: .day, value: -1, to: day) {
            day = yesterday
        }
        var count = 0
        while days.contains(day) {
            count += 1
            guard let previous = cal.date(byAdding: .day, value: -1, to: day) else { break }
            day = previous
        }
        return count
    }

    static func minutesToday(_ sessions: [FocusSession]) -> Int {
        let cal = Calendar.current
        let seconds = sessions
            .filter { $0.completed && cal.isDateInToday($0.startDate) }
            .reduce(0) { $0 + $1.focusedSeconds }
        return seconds / 60
    }

    static func minutesThisWeek(_ sessions: [FocusSession]) -> Int {
        guard let interval = Calendar.current.dateInterval(of: .weekOfYear, for: .now) else { return 0 }
        let seconds = sessions
            .filter { $0.completed && interval.contains($0.startDate) }
            .reduce(0) { $0 + $1.focusedSeconds }
        return seconds / 60
    }
}
