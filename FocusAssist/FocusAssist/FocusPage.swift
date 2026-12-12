// This file (FocusPage) is the Focus tab, the app's main page. It has the home screen where the user sets the timer and sees dashboard cards (HomeView), the screen shown while a session runs (SessionView), SessionViewModel, which counts the timer down, saves each session and loads the session's quote, the dashboard cards and the sheet for choosing them (StatCard, QuoteCard, DashboardEditorView), the list of possible cards (DashboardModule), the numbers shown on the cards (FocusStats), and the end-of-session notification (NotificationService).

import Foundation
import SwiftData
import SwiftUI
import UserNotifications

// Shown when the user taps the Focus tab (RootView, FocusAssistApp.swift). It creates the one SessionViewModel (`vm`) that holds the timer's state and hands it to SessionView through the "Start session" link (timerCard), so both screens use the same timer. The page is the timer card (timerCard) with the grid of dashboard cards under it. The grid shows the cards the user picked (modulesRaw, the saved key "dashboardModules", turned into a list by DashboardModule.parse), and the Customize button at the top right opens DashboardEditorView as a sheet. .task asks iOS for notification permission each time this page appears (NotificationService.requestAuthorization; iOS only shows the pop-up the first time). .onChange(of: defaultMinutes) resets the timer length when the user moves the Settings slider (SettingsView, SettingsPage.swift), and .onChange(of: selectedTitle) copies the task picked in the Task picker into vm.taskTitle (nil for "No task").
struct HomeView: View {
    @State private var vm = SessionViewModel()
    @State private var selectedTitle = ""
    @State private var showEditor = false
    @AppStorage("defaultMinutes") private var defaultMinutes = 25
    @AppStorage(DashboardModule.storageKey) private var modulesRaw = DashboardModule.defaultRaw

    @Query(filter: #Predicate<TaskItem> { $0.isDone == false },
           sort: \TaskItem.createdAt)
    private var openTasks: [TaskItem]
    @Query(sort: \FocusSession.startDate, order: .reverse) private var sessions: [FocusSession]
    @Query(sort: \FavoriteQuote.savedAt, order: .reverse) private var favorites: [FavoriteQuote]

    private var modules: [DashboardModule] { DashboardModule.parse(modulesRaw) }
    private let columns = [GridItem(.flexible(), spacing: 12), GridItem(.flexible(), spacing: 12)]

    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(spacing: 20) {
                    timerCard

                    LazyVGrid(columns: columns, spacing: 12) {
                        ForEach(modules) { module in
                            card(for: module)
                        }
                    }
                }
                .padding(24)
            }
            .navigationTitle("FocusAssist")
            .toolbar {
                ToolbarItem(placement: .topBarTrailing) {
                    Button {
                        showEditor = true
                    } label: {
                        Label("Customize", systemImage: "slider.horizontal.3")
                    }
                }
            }
            .sheet(isPresented: $showEditor) {
                DashboardEditorView()
            }
            .task { _ = await NotificationService.requestAuthorization() }
            .onChange(of: defaultMinutes) { _, new in vm.totalSeconds = new * 60 }
            .onChange(of: selectedTitle) { _, new in
                vm.taskTitle = new.isEmpty ? nil : new
            }
        }
    }

    // Links the Minutes wheel to vm.totalSeconds: the wheel shows the minutes part of the total, and when the user turns it, it sets the new minutes and keeps the seconds part. secondsBinding (below) does the same for the Seconds wheel.
    private var minutesBinding: Binding<Int> {
        Binding(get: { vm.totalSeconds / 60 },
                set: { vm.totalSeconds = $0 * 60 + vm.totalSeconds % 60 })
    }

    private var secondsBinding: Binding<Int> {
        Binding(get: { vm.totalSeconds % 60 },
                set: { vm.totalSeconds = (vm.totalSeconds / 60) * 60 + $0 })
    }

    // The rounded box at the top of the Focus tab: hourglass icon, the chosen length in large text, the Minutes and Seconds wheels, the Task picker (only drawn if the user has open tasks, TaskItem in TasksPage.swift), and the "Start session" button. The button is a NavigationLink that opens SessionView with `vm`; it is disabled while the chosen length is under 1 second.
    private var timerCard: some View {
        VStack(spacing: 20) {
            Image(systemName: "hourglass")
                .font(.system(size: 44))
                .foregroundStyle(.tint)
                .symbolEffect(.pulse)

            Text(SessionViewModel.format(vm.totalSeconds))
                .font(.system(size: 64, weight: .bold, design: .rounded))
                .monospacedDigit()
                .contentTransition(.numericText())

            HStack(spacing: 0) {
                Picker("Minutes", selection: minutesBinding) {
                    ForEach(0...180, id: \.self) { Text("\($0) min").tag($0) }
                }
                .pickerStyle(.wheel)
                .frame(maxWidth: .infinity)
                .clipped()
                Picker("Seconds", selection: secondsBinding) {
                    ForEach(0..<60, id: \.self) { Text("\($0) sec").tag($0) }
                }
                .pickerStyle(.wheel)
                .frame(maxWidth: .infinity)
                .clipped()
            }
            .frame(height: 110)

            if !openTasks.isEmpty {
                Picker("Task", selection: $selectedTitle) {
                    Text("No task").tag("")
                    ForEach(openTasks) { task in
                        Text(task.title).tag(task.title)
                    }
                }
                .pickerStyle(.menu)
            }

            NavigationLink {
                SessionView(vm: vm)
            } label: {
                Label("Start session", systemImage: "play.fill")
                    .font(.headline)
                    .frame(maxWidth: .infinity)
                    .padding(.vertical, 8)
            }
            .buttonStyle(.borderedProminent)
            .buttonBorderShape(.capsule)
            .disabled(vm.totalSeconds < 1)
        }
        .padding()
        .background(Color(.secondarySystemBackground), in: RoundedRectangle(cornerRadius: 24))
    }

    // Draws the dashboard card for one DashboardModule. Today, Streak and This week are StatCards (below) whose numbers come from FocusStats (below, this file) and the saved sessions; Open tasks is a StatCard showing the number of open tasks and the title of the first one; Saved quote is a QuoteCard (below) showing the newest saved quote (favorites is sorted newest first).
    @ViewBuilder
    private func card(for module: DashboardModule) -> some View {
        switch module {
        case .today:
            StatCard(title: module.title,
                     value: "\(FocusStats.minutesToday(sessions)) min",
                     icon: module.icon)
        case .streak:
            StatCard(title: module.title,
                     value: "\(FocusStats.streak(sessions)) days",
                     icon: module.icon)
        case .week:
            StatCard(title: module.title,
                     value: "\(FocusStats.minutesThisWeek(sessions)) min",
                     icon: module.icon)
        case .tasks:
            StatCard(title: module.title,
                     value: "\(openTasks.count)",
                     icon: module.icon,
                     subtitle: openTasks.first?.title)
        case .quote:
            QuoteCard(quote: favorites.first)
        }
    }
}

// Shown when the user taps "Start session" in HomeView.timerCard; HomeView passes in its `vm`. When it appears, .onAppear calls vm.start(...), which starts the countdown. While vm.state is .completed it shows completionView, otherwise timerView. The back button and tab bar are hidden so the user can't leave except with "Give up" (only shown while running), which calls vm.reset() and closes the screen. The session is also reset if this screen disappears while still running (.onDisappear). .onChange(of: scenePhase) watches whether the app is on screen: if the app goes to the background while Strict mode is on (the "strictMode" setting in SettingsView) and a session is running, it resets and closes the screen; when the app comes back to the front it calls vm.refresh(), because the timer can't tick while the app is in the background. When the session completes, the phone gives a success vibration (.sensoryFeedback). The sheet at the bottom is the "About the author" sheet (AuthorBioView, QuotesPage.swift), opened when `bioTarget` is set.
struct SessionView: View {
    @Bindable var vm: SessionViewModel
    @Environment(\.scenePhase) private var scenePhase
    @Environment(\.dismiss) private var dismiss
    @Environment(\.modelContext) private var modelContext
    @Query private var favorites: [FavoriteQuote]
    @State private var bioTarget: AuthorSheet?
    @AppStorage("strictMode") private var strictMode = true
    @AppStorage("notificationsEnabled") private var notificationsEnabled = true

    // How much of the circle is drawn: the fraction of the time still left (remaining divided by the chosen length), or 0 if the chosen length is 0.
    private var progress: Double {
        let total = Double(vm.totalSeconds)
        return total > 0 ? Double(vm.remaining) / total : 0
    }

    var body: some View {
        Group {
            if vm.state == .completed {
                completionView
            } else {
                timerView
            }
        }
        .animation(.spring(duration: 0.5), value: vm.state)
        .padding(24)
        .navigationBarBackButtonHidden(true)
        .toolbar(.hidden, for: .tabBar)   // no switching tabs mid-session
        .toolbar {
            if vm.state == .running {
                ToolbarItem(placement: .topBarLeading) {
                    Button("Give up", role: .destructive) {
                        vm.reset()
                        dismiss()
                    }
                }
            }
        }
        .onAppear { vm.start(context: modelContext, notify: notificationsEnabled) }
        .onDisappear { if vm.state == .running { vm.reset() } }
        .onChange(of: scenePhase) { _, phase in
            if phase == .background && strictMode && vm.state == .running {
                vm.reset()              // left the app → reset
                dismiss()
            } else if phase == .active {
                vm.refresh()
            }
        }
        .sensoryFeedback(.success, trigger: vm.state) { _, new in new == .completed }
        .sheet(item: $bioTarget) { target in
            AuthorBioView(author: target.name)
        }
    }

    // What the screen shows while the session runs: the line "Just you, the wall, and your work.", the picked task (if any), the circle that shrinks with the time left and the mm:ss countdown inside it, and under it the quote area. The quote area shows: a spinner while vm.isLoading is true; the quote, with a heart button and an "About <author>" button (not shown when the author is "Unknown"), when vm.quote is set; or, if the quote download failed, the red "Couldn't load a quote." label and a Retry button, which is vm.errorMessage (set in SessionViewModel.loadQuote(), below). Retry calls vm.loadQuote() again.
    private var timerView: some View {
        VStack(spacing: 32) {
            Text("Just you, the wall, and your work.")
                .font(.headline)
                .foregroundStyle(.secondary)

            if let title = vm.taskTitle {
                Label(title, systemImage: "checklist")
                    .font(.subheadline)
            }

            ZStack {
                Circle()
                    .stroke(.quaternary, lineWidth: 12)
                Circle()
                    .trim(from: 0, to: progress)
                    .stroke(.tint, style: StrokeStyle(lineWidth: 12, lineCap: .round))
                    .rotationEffect(.degrees(-90))
                    .animation(.linear(duration: 1), value: vm.remaining)
                Text(String(format: "%02d:%02d", vm.remaining / 60, vm.remaining % 60))
                    .font(.system(size: 56, weight: .bold, design: .rounded))
                    .monospacedDigit()
                    .contentTransition(.numericText(countsDown: true))
                    .animation(.default, value: vm.remaining)
            }
            .frame(width: 260, height: 260)

            Group {
                if vm.isLoading {
                    ProgressView()
                } else if let q = vm.quote {
                    VStack(spacing: 8) {
                        Text("“\(q.text)”").italic().multilineTextAlignment(.center)
                        Text("— \(q.author)").font(.caption).foregroundStyle(.secondary)
                        HStack(spacing: 16) {
                            Button {
                                toggleFavorite(q)
                            } label: {
                                Image(systemName: isFavorite(q) ? "heart.fill" : "heart")
                                    .symbolEffect(.bounce, value: isFavorite(q))
                            }
                            if q.author != "Unknown" {
                                Button("About \(q.author)") {
                                    bioTarget = AuthorSheet(name: q.author)
                                }
                                .font(.caption)
                            }
                        }
                        .buttonStyle(.borderless)
                    }
                    .padding()
                    .background(Color(.secondarySystemBackground), in: RoundedRectangle(cornerRadius: 16))
                    .transition(.opacity.combined(with: .move(edge: .bottom)))
                } else if let error = vm.errorMessage {
                    VStack(spacing: 8) {
                        Label(error, systemImage: "wifi.exclamationmark")
                            .foregroundStyle(.red)
                        Button("Retry") { Task { await vm.loadQuote() } }
                            .buttonStyle(.bordered)
                    }
                }
            }
            .animation(.easeOut(duration: 0.4), value: vm.quote?.q)
        }
    }

    // What the screen shows once vm.state is .completed (set by SessionViewModel.complete()): a green checkmark, "Session complete", the length focused, and a Done button that calls vm.acknowledge() and closes the screen, returning to the Focus tab.
    private var completionView: some View {
        VStack(spacing: 20) {
            Image(systemName: "checkmark.circle.fill")
                .font(.system(size: 96))
                .foregroundStyle(.green)
                .symbolEffect(.bounce, value: vm.state)
                .transition(.scale.combined(with: .opacity))
            Text("Session complete")
                .font(.title.bold())
            Text("\(SessionViewModel.format(vm.totalSeconds)) focused")
                .foregroundStyle(.secondary)
            Button("Done") {
                vm.acknowledge()
                dismiss()
            }
            .buttonStyle(.borderedProminent)
            .buttonBorderShape(.capsule)
            .padding(.top, 12)
        }
    }

    // True if a saved quote with the same text already exists (decides whether the heart is filled).
    private func isFavorite(_ q: Quote) -> Bool {
        favorites.contains { $0.text == q.text }
    }

    // Runs when the heart under the quote is tapped. If the quote is already saved it deletes the saved FavoriteQuote (QuotesPage.swift), otherwise it saves a new one.
    private func toggleFavorite(_ q: Quote) {
        if let existing = favorites.first(where: { $0.text == q.text }) {
            modelContext.delete(existing)
        } else {
            modelContext.insert(FavoriteQuote(text: q.text, author: q.author))
        }
    }
}

// Holds the current session's data (the properties listed at the end of this comment) and the functions that start, count down, stop and save it. HomeView creates it once and passes it to SessionView, so it is the same object each time the session screen opens or closes. @Observable makes the screens redraw whenever one of its properties changes (for example `remaining` every second, `quote` once downloaded), and @MainActor makes all of it run on the main thread, which is the one allowed to update the screen. Its properties: totalSeconds (the length the user picked), remaining (seconds left), state (SessionState, below), quote, isLoading and errorMessage (the quote area of SessionView.timerView), and taskTitle (the task picked in HomeView).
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

    // Runs when HomeView creates the view model. Sets the starting length from the "defaultMinutes" setting saved by SettingsView (SettingsPage.swift), or 25 minutes if none has been saved.
    init() {
        let saved = UserDefaults.standard.integer(forKey: "defaultMinutes")
        totalSeconds = (saved > 0 ? saved : 25) * 60
    }

    /// Whole minutes, at least 1 (stored with each session).
    // The chosen length in whole minutes, never less than 1. This is the number saved as plannedMinutes in the FocusSession record.
    var minutes: Int { max(1, totalSeconds / 60) }

    /// 90 -> "1:30"
    // Turns a number of seconds into minutes:seconds text, for example 90 becomes "1:30". Used by HomeView.timerCard and SessionView.completionView.
    static func format(_ seconds: Int) -> String {
        String(format: "%d:%02d", seconds / 60, seconds % 60)
    }

    // Runs when SessionView appears. Keeps the database `context` it is given (so record(completed:) and buildQuoteContext() can use it later), saves the start and end times, sets remaining to the full length and state to .running. If `notify` is true (the "notificationsEnabled" setting) it schedules the end-of-session notification (NotificationService.scheduleSessionEnd). Then `tickTask` calls refresh() once every second until the session stops, and the last line starts loadQuote() so a quote is downloaded for the session.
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
    // Called every second by `tickTask` in start(), and by SessionView when the app returns to the front. Works out the seconds left from the end time instead of counting down, so the number is still right after time in the background. When it reaches 0 it calls complete().
    func refresh() {
        guard state == .running, let endDate else { return }
        remaining = max(0, Int(ceil(endDate.timeIntervalSinceNow)))
        if remaining == 0 { complete() }
    }

    /// The user left (Strict mode), gave up, or navigated away.
    // Called when the session is stopped early: SessionView's "Give up" button, leaving the app in Strict mode, or the screen disappearing while running. If it was running it saves the session as not completed (record(completed: false), skipped if under 10 seconds), cancels the timer loop and the scheduled notification, clears the quote and sets state to .reset.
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
    // Called by the Done button on the completion screen (SessionView.completionView). Clears the quote, so the next session can't show this session's quote, and sets state back to .idle.
    func acknowledge() {
        quote = nil
        state = .idle
    }

    // Called by refresh() when remaining reaches 0. Stops the timer loop, sets state to .completed (which makes SessionView show the completion screen), cancels the scheduled notification, and saves the session as completed (record(completed: true)).
    private func complete() {
        guard state == .running else { return }
        tickTask?.cancel()
        state = .completed
        NotificationService.cancel()
        record(completed: true)
    }

    // Saves the session to the database as a FocusSession (HistoryPage.swift), which then shows up in HistoryView. If the session was finished, focusedSeconds is the full length; otherwise it is the time that passed since the start, up to the full length. A session abandoned within the first 10 seconds is not saved (an accidental tap). `startDate` is set to nil at the start so the same session can't be saved twice.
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

    // Called by start() when a session begins and by the Retry button in SessionView.timerView. Sets isLoading to true, then asks QuotePool.shared.next (APICalls.swift) for one quote: the one in its pool with the highest score (QuotePool.score gives a quote 2 points for each word it shares with the user's notes and open tasks and 1 point if its author is one the user has saved a quote from), using the context from buildQuoteContext() below; the result is stored in `quote`, which timerView displays. If that call throws any error (any of QuoteError in APICalls.swift), errorMessage is set to "Couldn't load a quote.", which timerView displays in red with the Retry button. isLoading is set back to false at the end either way.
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
    // Called by loadQuote(). Reads the user's notes, open tasks (plus the task picked for this session) and saved quotes from the database through `context` (the one given to start()), and packages them as a QuoteContext (APICalls.swift): the words longer than 3 letters from the notes and task titles, and the authors of the saved quotes, which QuotePool.score (APICalls.swift) compares each quote against. If the database can't be read, those lists are empty.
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

// The 4 stages of a session. idle: nothing running (before Start, or after Done). running: the timer is counting. completed: the timer reached 0, so SessionView shows the completion screen. reset: the session was stopped early. SessionView and SessionViewModel check this to decide which screen and buttons to show.
enum SessionState {
    case idle, running, completed, reset
}

// One small dashboard card: an icon, a large value, the title, and an optional smaller line under it (the Open tasks card uses it for the first task's title). Drawn by HomeView.card(for:).
struct StatCard: View {
    let title: String
    let value: String
    let icon: String
    var subtitle: String? = nil

    var body: some View {
        VStack(alignment: .leading, spacing: 6) {
            Image(systemName: icon)
                .foregroundStyle(.tint)
            Text(value)
                .font(.title2.bold())
                .monospacedDigit()
                .lineLimit(1)
                .minimumScaleFactor(0.6)
            Text(title)
                .font(.caption)
                .foregroundStyle(.secondary)
            if let subtitle {
                Text(subtitle)
                    .font(.caption2)
                    .foregroundStyle(.secondary)
                    .lineLimit(1)
            }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .padding()
        .background(Color(.secondarySystemBackground), in: RoundedRectangle(cornerRadius: 16))
    }
}

// The "Saved quote" dashboard card: shows the newest saved quote and its author, or a hint to heart a quote if none are saved yet. HomeView.card(for:) passes it `favorites.first`.
struct QuoteCard: View {
    let quote: FavoriteQuote?

    var body: some View {
        VStack(alignment: .leading, spacing: 6) {
            Image(systemName: "quote.bubble")
                .foregroundStyle(.tint)
            if let quote {
                Text("“\(quote.text)”")
                    .font(.footnote)
                    .italic()
                    .lineLimit(5)
                Text("— \(quote.author)")
                    .font(.caption2)
                    .foregroundStyle(.secondary)
                    .lineLimit(1)
            } else {
                Text("Heart a quote during a session and it shows up here.")
                    .font(.footnote)
                    .foregroundStyle(.secondary)
            }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .padding()
        .background(Color(.secondarySystemBackground), in: RoundedRectangle(cornerRadius: 16))
    }
}

// Opened by the Customize button on the Focus tab (HomeView). "On your dashboard" lists the cards being shown, which can be dragged to reorder (.onMove) or swiped to remove (.onDelete); "Add" lists the cards not shown, and tapping one adds it to the end. Every change builds a new comma-separated text with DashboardModule.encode and saves it in modulesRaw (the saved key "dashboardModules"), and HomeView redraws because it reads the same saved key. `editMode` is always active so the drag and delete controls are always visible.
/// Sheet where the user adds, removes and rearranges dashboard cards.
struct DashboardEditorView: View {
    @Environment(\.dismiss) private var dismiss
    @AppStorage(DashboardModule.storageKey) private var modulesRaw = DashboardModule.defaultRaw

    /// Changes each time a card is added, so the list is rebuilt and the new
    /// row gets its delete and reorder controls straight away.
    @State private var addCount = 0
    @State private var editMode: EditMode = .active

    private var enabled: [DashboardModule] { DashboardModule.parse(modulesRaw) }
    private var available: [DashboardModule] {
        DashboardModule.allCases.filter { !enabled.contains($0) }
    }

    var body: some View {
        NavigationStack {
            List {
                Section("On your dashboard") {
                    ForEach(enabled) { module in
                        Label(module.title, systemImage: module.icon)
                    }
                    .onMove { from, to in
                        var list = enabled
                        list.move(fromOffsets: from, toOffset: to)
                        modulesRaw = DashboardModule.encode(list)
                    }
                    .onDelete { offsets in
                        var list = enabled
                        list.remove(atOffsets: offsets)
                        modulesRaw = DashboardModule.encode(list)
                    }
                }

                if !available.isEmpty {
                    Section("Add") {
                        ForEach(available) { module in
                            Button {
                                modulesRaw = DashboardModule.encode(enabled + [module])
                                addCount += 1
                            } label: {
                                Label("Add \(module.title)", systemImage: "plus.circle")
                            }
                        }
                    }
                }
            }
            .id(addCount)
            .environment(\.editMode, $editMode)
            .navigationTitle("Customize")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .confirmationAction) {
                    Button("Done") { dismiss() }
                }
            }
        }
    }
}

// The 5 possible dashboard cards. `title` and `icon` are the name and symbol each card shows (in HomeView and DashboardEditorView). The user's choice and order are saved as one text like "today,streak,tasks,quote" under storageKey: parse turns that text into a list of cases (ignoring any unknown names) and encode turns a list back into that text. defaultRaw is what is used until the user customizes.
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

// Called by HomeView.card(for:) with the saved sessions to get the numbers for the Streak, Today and This week cards. Only sessions the user finished are counted. streak counts the days in a row with a finished session (the same calculation as HistoryView.streak in HistoryPage.swift); minutesToday adds the focused minutes of sessions started today; minutesThisWeek does the same for the current calendar week.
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

// Handles the "Session complete" notification that iOS shows when the timer ends while the user is outside the app (possible when Strict mode is off). requestAuthorization() is called by HomeView's .task and asks the user to allow alerts and sounds. scheduleSessionEnd(after:) is called by SessionViewModel.start() when notifications are on and tells iOS to show the notification after that many seconds. cancel() is called by SessionViewModel.reset() and complete() and removes the scheduled notification.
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
