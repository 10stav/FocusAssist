import Foundation

/// Cards the user can show on the Home dashboard. The choice and order are
/// stored as a comma-separated string with @AppStorage.
enum DashboardModule: String, CaseIterable, Identifiable {
    case today, streak, week, tasks, quote

    var id: String { rawValue }

    var title: String {
        switch self {
        case .today: return "Today"
        case .streak: return "Streak"
        case .week: return "This week"
        case .tasks: return "Open tasks"
        case .quote: return "Saved quote"
        }
    }

    var icon: String {
        switch self {
        case .today: return "sun.max"
        case .streak: return "flame"
        case .week: return "calendar"
        case .tasks: return "checklist"
        case .quote: return "quote.bubble"
        }
    }

    static let storageKey = "dashboardModules"
    static let defaultRaw = "today,streak,tasks,quote"

    static func parse(_ raw: String) -> [DashboardModule] {
        raw.split(separator: ",").compactMap { DashboardModule(rawValue: String($0)) }
    }

    static func encode(_ modules: [DashboardModule]) -> String {
        modules.map { $0.rawValue }.joined(separator: ",")
    }
}
