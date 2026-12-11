import SwiftUI
import SwiftData

@MainActor
@Observable
final class SessionViewModel {
    /// Chosen session length in seconds (any value, to the second).
    var totalSeconds: Int
    var remaining = 0
    var state: SessionState = .idle
    var quote: Quote?
    var isLoading = false
    var errorMessage: String?
    var taskTitle: String?

    private var tickTask: Task<Void, Never>?
    private var startDate: Date?
    private var endDate: Date?
    private var context: ModelContext?

    init() {
        let saved = UserDefaults.standard.integer(forKey: "defaultMinutes")
        totalSeconds = (saved > 0 ? saved : 25) * 60
    }

    /// Whole minutes, at least 1 (stored with each session).
    var minutes: Int { max(1, totalSeconds / 60) }

    /// 90 -> "1:30"
    static func format(_ seconds: Int) -> String {
        String(format: "%d:%02d", seconds / 60, seconds % 60)
    }

    // MARK: - Session lifecycle

    func start(context: ModelContext, notify: Bool) {
        self.context = context
        let now = Date()
        let total = totalSeconds
        let end = now.addingTimeInterval(TimeInterval(total))
        startDate = now
        endDate = end
        remaining = total
        state = .running

        if notify {
            NotificationService.scheduleSessionEnd(after: TimeInterval(total))
        }

        tickTask?.cancel()
        tickTask = Task {
            while !Task.isCancelled {
                try? await Task.sleep(for: .seconds(1))
                if Task.isCancelled { return }
                self.refresh()
                if self.state != .running { return }
            }
        }

        Task { await loadQuote() }
    }

    /// Recomputes the time left from the end date. Called every second and
    /// when the app returns to the foreground.
    func refresh() {
        guard state == .running, let endDate else { return }
        remaining = max(0, Int(ceil(endDate.timeIntervalSinceNow)))
        if remaining == 0 { complete() }
    }

    /// The user left (Strict mode), gave up, or navigated away.
    func reset() {
        tickTask?.cancel()
        if state == .running { record(completed: false) }
        NotificationService.cancel()
        remaining = 0
        quote = nil
        endDate = nil
        state = .reset
    }

    /// Called from the completion screen's Done button.
    func acknowledge() {
        quote = nil
        state = .idle
    }

    private func complete() {
        guard state == .running else { return }
        tickTask?.cancel()
        state = .completed
        NotificationService.cancel()
        record(completed: true)
    }

    private func record(completed: Bool) {
        guard let startDate, let context else { return }
        self.startDate = nil

        let planned = totalSeconds
        let elapsed = completed
            ? planned
            : min(planned, max(0, Int(Date().timeIntervalSince(startDate))))
        // Ignore accidental taps (abandoned within 10 seconds).
        if !completed && elapsed < 10 { return }

        context.insert(FocusSession(startDate: startDate,
                                    plannedMinutes: minutes,
                                    focusedSeconds: elapsed,
                                    completed: completed,
                                    taskTitle: taskTitle))
        try? context.save()
    }

    // MARK: - Quote API

    func loadQuote() async {
        isLoading = true
        errorMessage = nil
        do {
            quote = try await QuotePool.shared.next(context: buildQuoteContext())
        } catch {
            errorMessage = "Couldn't load a quote."
        }
        isLoading = false
    }

    /// Gathers notes, open tasks and favorites so the quote pool can rank quotes.
    private func buildQuoteContext() -> QuoteContext {
        guard let context else { return QuoteContext() }
        let notes = (try? context.fetch(FetchDescriptor<NoteItem>())) ?? []
        let openTasks = (try? context.fetch(
            FetchDescriptor<TaskItem>(predicate: #Predicate<TaskItem> { $0.isDone == false })
        )) ?? []
        let favorites = (try? context.fetch(FetchDescriptor<FavoriteQuote>())) ?? []

        var taskTexts = openTasks.map { $0.title }
        if let taskTitle { taskTexts.append(taskTitle) }
        return QuoteContext.make(notes: notes.map { $0.text },
                                 tasks: taskTexts,
                                 favorites: favorites)
    }
}
