// This file (HistoryPage) is the History tab: three summary numbers (Streak, Total focused, Sessions), a bar chart of focused minutes per day, and the list of every session. It also defines FocusSession, the class whose objects are the saved sessions: when a session ends, SessionViewModel.record(completed:) (FocusPage.swift) creates one FocusSession object and writes it to the SwiftData database with context.insert(...) and context.save(), and HistoryView's @Query loads them back.

import Charts
import Foundation
import SwiftData
import SwiftUI

// One bar of the chart: a day and how many minutes were focused that day. HistoryView.dayTotals (below, this file) builds a list of these and the chart draws one bar for each.
/// Focused minutes for one calendar day (feeds the chart).
struct DayTotal: Identifiable {
    let day: Date
    let minutes: Int
    var id: Date { day }
}

// The two choices of the Week/Month picker above the chart in HistoryView. `days` is how many days the chart shows: 7 for Week, 30 for Month.
enum ChartRange: String, CaseIterable, Identifiable {
    case week = "Week"
    case month = "Month"

    var id: String { rawValue }
    var days: Int { self == .week ? 7 : 30 }
}

// Shown when the user taps the History tab (RootView, FocusAssistApp.swift). @Query loads every saved FocusSession (newest first) and the page redraws whenever one is added or deleted. Sessions are saved by SessionViewModel.record(completed:) (FocusPage.swift). The page shows three numbers (Streak, Total focused, Sessions) and the bar chart, which only count sessions the user finished, then a list of all sessions, finished or not.
struct HistoryView: View {
    @Environment(\.modelContext) private var modelContext
    @Query(sort: \FocusSession.startDate, order: .reverse) private var sessions: [FocusSession]
    @State private var range: ChartRange = .week
    @State private var selectedDate: Date?

    // Only the sessions the user finished (completed is true). A session the user gave up on or left is saved too, but it is left out of the streak, total, count and chart.
    private var completedSessions: [FocusSession] {
        sessions.filter { $0.completed }
    }

    // Adds up the focused seconds of the finished sessions and divides by 60 (whole minutes). Used for the "Total focused" number.
    private var totalMinutes: Int {
        completedSessions.reduce(0) { $0 + $1.focusedSeconds } / 60
    }

    /// Consecutive days (ending today or yesterday) with at least one completed session.
    // Number of days in a row with at least one finished session. It starts counting at today, or at yesterday if there is no finished session today yet (so the streak isn't lost until a whole day is missed), and goes back one day at a time until it reaches a day with none. FocusStats.streak (FocusPage.swift) does the same calculation for the Streak card on the Focus tab.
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

    // Builds the chart's bars: one DayTotal for each of the last 7 or 30 days (range.days), oldest first. Each one is the minutes from the finished sessions that started that day, or 0 if there were none.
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

    // The bar the user is touching on the chart (selectedDate is set by .chartXSelection below), or nil when they aren't touching one.
    private var selected: DayTotal? {
        guard let selectedDate else { return nil }
        return dayTotals.first { Calendar.current.isDate($0.day, inSameDayAs: selectedDate) }
    }

    // The total written as hours and minutes, like "2h 15m", for the "Total focused" number.
    private var totalText: String {
        "\(totalMinutes / 60)h \(totalMinutes % 60)m"
    }

    // Draws the page: the 3 numbers in the first section, then the Week/Month picker and the chart. Touching or dragging on the chart highlights that day's bar and shows its minutes above it (the RuleMark). The x-axis labels every day on Week and every 7th day on Month. The last section is the session list (row(_:)), or the "No sessions yet" message if the list is empty; swiping a session deletes it through delete(at:).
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

    // Draws one of the 3 summary numbers: the value in large text with its title under it.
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

    // Draws one session in the list: a green checkmark if it was finished or a grey x if it was not, the task the user picked (or "Focus session" if none), the date and time it started, and the minutes actually focused.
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

    // Runs when the user swipes a session and taps Delete. `offsets` is the position(s) of the swiped row(s), and this removes the matching FocusSession(s) from the database.
    private func delete(at offsets: IndexSet) {
        for index in offsets {
            modelContext.delete(sessions[index])
        }
    }
}

// One object of this class is one saved session. @Model tells SwiftData to store objects of this class in the on-device database (created by .modelContainer in FocusAssistApp.swift). When a session ends (the timer reaches zero, or the user gives up or leaves), SessionViewModel.record(completed:) (FocusPage.swift) creates one object and saves it with context.insert(...) and context.save(): `plannedMinutes` is the length the user chose, `focusedSeconds` is how long they actually focused (the full length if finished), `completed` is true only if the timer reached zero, and `taskTitle` is the task picked on the Focus tab, if any.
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
