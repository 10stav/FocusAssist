import SwiftUI
import SwiftData
import Charts

/// Focused minutes for one calendar day (feeds the chart).
struct DayTotal: Identifiable {
    let day: Date
    let minutes: Int
    var id: Date { day }
}

enum ChartRange: String, CaseIterable, Identifiable {
    case week = "Week"
    case month = "Month"

    var id: String { rawValue }
    var days: Int { self == .week ? 7 : 30 }
}

struct HistoryView: View {
    @Environment(\.modelContext) private var modelContext
    @Query(sort: \FocusSession.startDate, order: .reverse) private var sessions: [FocusSession]
    @State private var range: ChartRange = .week
    @State private var selectedDate: Date?

    // MARK: - Derived data

    private var completedSessions: [FocusSession] {
        sessions.filter { $0.completed }
    }

    private var totalMinutes: Int {
        completedSessions.reduce(0) { $0 + $1.focusedSeconds } / 60
    }

    /// Consecutive days (ending today or yesterday) with at least one completed session.
    private var streak: Int {
        let cal = Calendar.current
        let days = Set(completedSessions.map { cal.startOfDay(for: $0.startDate) })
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

    private var dayTotals: [DayTotal] {
        let cal = Calendar.current
        let today = cal.startOfDay(for: .now)
        let byDay = Dictionary(grouping: completedSessions) { cal.startOfDay(for: $0.startDate) }
        return (0..<range.days).reversed().compactMap { offset in
            guard let day = cal.date(byAdding: .day, value: -offset, to: today) else { return nil }
            let seconds = byDay[day]?.reduce(0) { $0 + $1.focusedSeconds } ?? 0
            return DayTotal(day: day, minutes: seconds / 60)
        }
    }

    private var selected: DayTotal? {
        guard let selectedDate else { return nil }
        return dayTotals.first { Calendar.current.isDate($0.day, inSameDayAs: selectedDate) }
    }

    private var totalText: String {
        "\(totalMinutes / 60)h \(totalMinutes % 60)m"
    }

    // MARK: - Body

    var body: some View {
        NavigationStack {
            List {
                Section {
                    HStack {
                        stat("Streak", "\(streak) d")
                        stat("Total focused", totalText)
                        stat("Sessions", "\(completedSessions.count)")
                    }
                }

                Section("Focus time") {
                    Picker("Range", selection: $range) {
                        ForEach(ChartRange.allCases) { r in
                            Text(r.rawValue).tag(r)
                        }
                    }
                    .pickerStyle(.segmented)

                    Chart {
                        ForEach(dayTotals) { item in
                            BarMark(x: .value("Day", item.day, unit: .day),
                                    y: .value("Minutes", item.minutes))
                                .foregroundStyle(item.day == selected?.day
                                                 ? Color.accentColor
                                                 : Color.accentColor.opacity(0.5))
                        }
                        if let selected {
                            RuleMark(x: .value("Selected", selected.day, unit: .day))
                                .foregroundStyle(Color.secondary.opacity(0.3))
                                .annotation(position: .top,
                                            overflowResolution: .init(x: .fit(to: .chart), y: .disabled)) {
                                    Text("\(selected.minutes) min")
                                        .font(.caption.bold())
                                        .padding(6)
                                        .background(.thinMaterial, in: RoundedRectangle(cornerRadius: 8))
                                }
                        }
                    }
                    .chartXSelection(value: $selectedDate)
                    .chartXAxis {
                        AxisMarks(values: .stride(by: .day, count: range == .week ? 1 : 7)) { _ in
                            AxisGridLine()
                            AxisTick()
                            AxisValueLabel(format: .dateTime.month(.abbreviated).day())
                        }
                    }
                    .frame(height: 200)
                }

                Section("Sessions") {
                    if sessions.isEmpty {
                        ContentUnavailableView("No sessions yet",
                                               systemImage: "hourglass",
                                               description: Text("Finish a session and it shows up here."))
                    } else {
                        ForEach(sessions) { session in
                            row(session)
                        }
                        .onDelete(perform: delete)
                    }
                }
            }
            .navigationTitle("History")
        }
    }

    // MARK: - Pieces

    private func stat(_ title: String, _ value: String) -> some View {
        VStack(spacing: 2) {
            Text(value)
                .font(.title3.bold())
                .monospacedDigit()
            Text(title)
                .font(.caption)
                .foregroundStyle(.secondary)
        }
        .frame(maxWidth: .infinity)
    }

    private func row(_ session: FocusSession) -> some View {
        HStack {
            Image(systemName: session.completed ? "checkmark.circle.fill" : "xmark.circle")
                .foregroundStyle(session.completed ? Color.green : Color.secondary)
            VStack(alignment: .leading, spacing: 2) {
                Text(session.taskTitle ?? "Focus session")
                Text(session.startDate, format: .dateTime.month().day().hour().minute())
                    .font(.caption)
                    .foregroundStyle(.secondary)
            }
            Spacer()
            Text("\(session.focusedSeconds / 60) min")
                .monospacedDigit()
        }
    }

    private func delete(at offsets: IndexSet) {
        for index in offsets {
            modelContext.delete(sessions[index])
        }
    }
}
